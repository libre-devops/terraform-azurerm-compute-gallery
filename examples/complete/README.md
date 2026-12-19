<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

Exercises the fuller surface of this module. The environment comes from the Terraform workspace
(`terraform.workspace`), not a variable. Run it with `just e2e complete`, which applies the stack
then always destroys it.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
locals {
  location = lookup(var.regions, var.loc, "uksouth")
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  environment  = "prd"
  cost_centre  = "1888/67"
  owner        = "platform@example.com"
  hidden_title = "ldo-compute-gallery-complete"

  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo

  additional_tags = {
    Application = "terraform-azurerm-compute-gallery"
    ManagedBy   = "Terraform"
  }
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [
    {
      name     = "rg-${var.short}-${var.loc}-${terraform.workspace}-gal-cmp"
      location = local.location
      tags     = module.tags.tags
    },
  ]
}

# A user-assigned identity for the gallery, the shape Learn documents for reading VM application
# packages by blob URL. Grant it a blob data role on the package storage account to use it.
module "identity" {
  source  = "libre-devops/user-assigned-managed-identity/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-${var.short}-${var.loc}-${terraform.workspace}-gal-cmp"]
  location          = local.location
  tags              = module.tags.tags

  user_assigned_identities = {
    "id-${var.short}-${var.loc}-${terraform.workspace}-gal-cmp" = {}
  }
}

# Complete call: every input. sharing is set explicitly to Private so the block is exercised; Groups
# shares with chosen subscriptions or tenants, and Community publishes the images to every Azure
# user (the module warns when it is used).
module "gallery" {
  source = "../../"

  name              = "gal${var.short}${var.loc}${terraform.workspace}cmp"
  location          = local.location
  resource_group_id = module.rg.ids["rg-${var.short}-${var.loc}-${terraform.workspace}-gal-cmp"]
  description       = "Golden images built by Packer, from libre-devops/packer-images."
  tags              = module.tags.tags

  sharing = {
    permission = "Private"
  }

  identity = {
    type         = "UserAssigned"
    identity_ids = [module.identity.ids["id-${var.short}-${var.loc}-${terraform.workspace}-gal-cmp"]]
  }

  timeouts = {
    create = "45m"
    delete = "45m"
  }
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.0.0, < 3.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_gallery"></a> [gallery](#module\_gallery) | ../../ | n/a |
| <a name="module_identity"></a> [identity](#module\_identity) | libre-devops/user-assigned-managed-identity/azurerm | ~> 5.0 |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_branch. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_repo. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_gallery_id"></a> [gallery\_id](#output\_gallery\_id) | The id of the gallery. |
| <a name="output_gallery_name"></a> [gallery\_name](#output\_gallery\_name) | The name of the gallery. |
| <a name="output_gallery_unique_name"></a> [gallery\_unique\_name](#output\_gallery\_unique\_name) | The unique name Azure gives the gallery. |
<!-- END_TF_DOCS -->
