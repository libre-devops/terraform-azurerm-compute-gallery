locals {
  location = lookup(var.regions, var.loc, "uksouth")
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [
    {
      name     = "rg-${var.short}-${var.loc}-${terraform.workspace}-gal-min"
      location = local.location
      tags     = module.tags.tags
    },
  ]
}

# Minimal call: a private gallery, shared only through Azure RBAC. Gallery names cannot contain
# hyphens. The environment comes from the Terraform workspace.
module "gallery" {
  source = "../../"

  name              = "gal${var.short}${var.loc}${terraform.workspace}min"
  location          = local.location
  resource_group_id = module.rg.ids["rg-${var.short}-${var.loc}-${terraform.workspace}-gal-min"]
  tags              = module.tags.tags
}
