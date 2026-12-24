# This module's galleries are private unless you share them. In an HCP Terraform or Terraform Enterprise
# policy set this checks every azurerm_shared_image_gallery in a plan, whichever module or resource block
# it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_shared_image_gallery" "gallery_is_not_public" {
  enforcement_level = "advisory"

  locals {
    # A gallery with no sharing block is private.
    not_public = core::alltrue([for sharing in attrs.sharing : sharing.permission == "Private" || sharing.permission == "Groups"])
  }

  enforce {
    condition     = local.not_public
    error_message = "Leave out the sharing block, or set its permission to Groups, so that the images are not offered to every Azure user. Ignore this for a community gallery you mean to publish; changing it replaces the gallery."
  }
}
