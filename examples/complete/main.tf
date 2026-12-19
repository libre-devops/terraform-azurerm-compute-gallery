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
