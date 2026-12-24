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

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.0.0, < 3.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.0.0, < 3.0.0 |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 5.0.0, < 6.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource_action.gallery_identity](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource_action) | resource |
| [azurerm_shared_image_gallery.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/shared_image_gallery) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_description"></a> [description](#input\_description) | A description of the gallery. | `string` | `null` | no |
| <a name="input_gallery_api_version"></a> [gallery\_api\_version](#input\_gallery\_api\_version) | API version of Microsoft.Compute/galleries for the azapi PATCH that sets the gallery's managed<br/>identity (see identity). 2024-03-03 is the first version with identity on a gallery. The PATCH<br/>is an azapi\_resource\_action, which sends the body without checking it against azapi's embedded<br/>schema, so there is no schema\_validation\_enabled switch; ARM checks the body. | `string` | `"2024-03-03"` | no |
| <a name="input_identity"></a> [identity](#input\_identity) | Managed identity for the gallery, opt-in: unset, or { type = "None" }, means no identity and no<br/>azapi call. The gallery uses it to read VM application packages from a storage account by plain<br/>blob URL instead of a SAS URL, with a user-assigned identity that has a blob data role on the<br/>storage account (the module grants no roles). UserAssigned and<br/>"SystemAssigned, UserAssigned" take identity\_ids. azurerm has no identity block for a gallery,<br/>so the module sets it with an azapi PATCH after the gallery is created or updated (see the<br/>README). | <pre>object({<br/>    type         = string<br/>    identity_ids = optional(list(string))<br/>  })</pre> | `null` | no |
| <a name="input_location"></a> [location](#input\_location) | The Azure region for the gallery, for example uksouth. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | The gallery name: 1 to 80 letters, digits, underscores and periods, starting and ending with a<br/>letter or digit. Gallery names cannot contain hyphens. | `string` | n/a | yes |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | The id of the resource group for the gallery (the rg module's ids output). The name is parsed from it. | `string` | n/a | yes |
| <a name="input_sharing"></a> [sharing](#input\_sharing) | How the gallery is shared. Omit it (null), or set permission = "Private", for a private gallery<br/>shared only through Azure RBAC: either way the gallery gets no sharing block, since Azure refuses<br/>one, even Private, unless the subscription has the Microsoft.Compute/SIGSharing feature<br/>registered. Groups shares it with chosen subscriptions or tenants and Community makes it a public<br/>community gallery (which needs the community\_gallery details); both need that feature. Changing<br/>it replaces the gallery. | <pre>object({<br/>    permission = string<br/>    community_gallery = optional(object({<br/>      eula            = string<br/>      prefix          = string<br/>      publisher_email = string<br/>      publisher_uri   = string<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the gallery. | `map(string)` | `{}` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | Timeouts for the gallery's create, read, update and delete operations, for example 30m, also applied to the identity PATCH. Unset keys use the provider's defaults. | <pre>object({<br/>    create = optional(string)<br/>    read   = optional(string)<br/>    update = optional(string)<br/>    delete = optional(string)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_id"></a> [id](#output\_id) | The id of the gallery. |
| <a name="output_identity_principal_id"></a> [identity\_principal\_id](#output\_identity\_principal\_id) | The principal id of the gallery's system-assigned identity, as returned by the module's azapi identity PATCH (null where the gallery has no system-assigned identity: identity unset, None or UserAssigned only). |
| <a name="output_location"></a> [location](#output\_location) | The Azure region of the gallery. |
| <a name="output_name"></a> [name](#output\_name) | The name of the gallery. |
| <a name="output_resource_group_name"></a> [resource\_group\_name](#output\_resource\_group\_name) | The name of the gallery's resource group. |
| <a name="output_tags"></a> [tags](#output\_tags) | The tags on the gallery. |
| <a name="output_unique_name"></a> [unique\_name](#output\_unique\_name) | The unique name Azure gives the gallery, which community and shared galleries are addressed by. |
<!-- END_TF_DOCS -->
