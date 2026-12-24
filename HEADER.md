<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Compute Gallery

One Azure Compute Gallery, the container for image definitions, image versions and gallery applications.

[![CI](https://github.com/libre-devops/terraform-azurerm-compute-gallery/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-compute-gallery/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-compute-gallery?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-compute-gallery/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-compute-gallery)](./LICENSE)

---

## Overview

One gallery per module call. It holds image definitions, which the
[compute-gallery-image](https://registry.terraform.io/modules/libre-devops/compute-gallery-image/azurerm)
module creates from this module's `id`. Image versions are usually published by the tool that builds
them, such as Packer, rather than by Terraform. The resource group is passed by id.

- **Private by default.** Without `sharing` the gallery is private and shared through Azure RBAC.
- **Public galleries are visible in the plan.** A `Community` gallery makes its images public to
  every Azure user, and the module emits a warning in the plan when a gallery is public.
- **Optional managed identity.** The gallery can read VM application packages by blob URL with a
  managed identity instead of a SAS URL. It is opt-in, and set through azapi because azurerm has no
  identity block for a gallery (see [Identity](#identity)).

## Usage

```hcl
module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [
    { name = "rg-ldo-uks-prd-images", location = "uksouth" },
  ]
}

module "gallery" {
  source  = "libre-devops/compute-gallery/azurerm"
  version = "~> 5.0"

  name              = "galldouksprd01"
  location          = "uksouth"
  resource_group_id = module.rg.ids["rg-ldo-uks-prd-images"]
}
```

Gallery names allow letters, digits, underscores and periods, but not hyphens. Without `sharing`, or
with `sharing.permission = "Private"`, the gallery is private and shared through Azure RBAC, and has no
sharing block: Azure refuses any sharing block, even a private one, unless the subscription has the
`Microsoft.Compute/SIGSharing` feature registered, which `Groups` and `Community` need. `sharing.permission = "Groups"` shares it with
chosen subscriptions or tenants, and `"Community"` makes it a public community gallery, which needs
the `community_gallery` details; the module emits a warning in the plan when a gallery is public.

## Identity

The gallery's managed identity is opt-in: with `identity` unset, or `{ type = "None" }`, the gallery
has none and the module makes no azapi call. With an identity, the gallery reads VM application
packages from a storage account by plain blob URL, without a SAS URL and with shared key access off
on the account, using a user-assigned identity that has a blob data role on the account
([Publish VM applications using managed identity](https://learn.microsoft.com/azure/virtual-machines/vm-applications-publish-with-managed-identity)).
The gallery tries the URL first and falls back to the identity, so an identity with no role changes
nothing. The module grants no roles.

```hcl
module "identity" {
  source  = "libre-devops/user-assigned-managed-identity/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-ldo-uks-prd-images"]
  location          = "uksouth"

  user_assigned_identities = {
    "id-ldo-uks-prd-gallery" = {}
  }
}

module "gallery" {
  source  = "libre-devops/compute-gallery/azurerm"
  version = "~> 5.2"

  name              = "galldouksprd01"
  location          = "uksouth"
  resource_group_id = module.rg.ids["rg-ldo-uks-prd-images"]

  identity = {
    type         = "UserAssigned"
    identity_ids = [module.identity.ids["id-ldo-uks-prd-gallery"]]
  }
}
```

`identity.type` takes the types ARM accepts on a gallery: `None`, `SystemAssigned`, `UserAssigned`
and `"SystemAssigned, UserAssigned"`. The user-assigned types take `identity_ids`. The linked guide
covers a user-assigned identity only.

**How it is set.** azurerm 5.16.0 has no identity block for a gallery, so the module sends a `PATCH`
of `Microsoft.Compute/galleries` that carries only `identity` (`azapi_resource_action.gallery_identity`,
at `gallery_api_version`, default `2024-03-03`, the first version with an identity on a gallery). The
`PATCH` runs again after every update of the gallery, because an azurerm update may remove the
identity. `identity_principal_id` is the system-assigned identity's principal id from the `PATCH`
response.

**Ordering.** Every output that hands the gallery on (`id`, `name`, `unique_name` and the rest) waits
for the identity `PATCH`, so an image definition created from `id` starts only after the module has
finished writing to the gallery.

**Removing it.** The `PATCH` does nothing on destroy, and the module never reads the identity back. An
identity set earlier stays on the gallery when `identity` is unset or set to `None`: remove it by
hand, for example with `az sig identity remove` ([az sig](https://learn.microsoft.com/cli/azure/sig)).
ARM's identity contract lets a `PATCH` merge `userAssignedIdentities` rather than replace them, so an
id dropped from `identity_ids` may stay attached; detach it in Azure.

## Upgrading from 5.1.x to 5.2.0

- **The module now requires the `azure/azapi` provider** (`>= 2.0.0, < 3.0.0`) as well as azurerm,
  for the identity `PATCH`. Run `terraform init -upgrade` so the lock file gains it, and configure it
  in the root module as you do azurerm (`provider "azapi" {}`; the examples set `use_oidc = true`).
- **Nothing changes for an existing gallery.** The identity is opt-in: with `identity` unset the plan
  shows no change and no azapi resource.
- **New inputs** `identity` and `gallery_api_version`, and a **new output**, `identity_principal_id`.
  The existing outputs now wait for the identity `PATCH` (see [Identity](#identity)).

## Upgrading from 2.x

5.0.0 is a rewrite on the Libre DevOps module template, for azurerm 5, and its major version now
follows azurerm's. One call makes one gallery:

| 2.x | 5.x |
| --- | --- |
| `compute_gallery`, a list of galleries | one gallery per module call: `name`, `location`, `description`, `tags` and `sharing` are top-level inputs |
| `compute_gallery[*].rg_name` | `resource_group_id`, the resource group's id |
| `location` defaulted to `uksouth` | `location` is required |
| `description` had a default | `description` defaults to none |
| `sharing.permission` defaulted to `Groups` and was title-cased | `sharing.permission` is required when `sharing` is set, and must be `Private`, `Groups` or `Community` exactly |
| no timeouts | `timeouts` |

Outputs are now single values (`id`, `name`, `unique_name`, `location`, `resource_group_name`,
`tags`) rather than maps keyed by gallery name. To keep an existing gallery, move it in state:
`terraform state mv 'module.<name>.azurerm_shared_image_gallery.compute_gallery["<gallery>"]' 'module.<name>.azurerm_shared_image_gallery.this'`.

## Examples

- [`examples/minimal`](./examples/minimal): a private gallery, required inputs only.
- [`examples/complete`](./examples/complete): every input, with a user-assigned identity from the
  user-assigned-managed-identity module.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `gallery_is_not_public` | `azurerm_shared_image_gallery` | Leave out the sharing block, or set its permission to Groups, so that the images are not offered to every Azure user. Ignore this for a community gallery you mean to publish; changing it replaces the gallery. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform policies and
their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror the action,
including the storage firewall dance; `just e2e` applies an example then always destroys it,
defaulting to `minimal`, so nothing is left running). Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Where the finding is out of this module's
scope, point the justification at the Libre DevOps module that does address it (for example the
private-endpoint module). Both the file and this table are reviewed in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.
