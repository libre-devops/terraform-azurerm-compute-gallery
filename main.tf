# One Azure Compute Gallery (azurerm_shared_image_gallery), the container for image definitions,
# image versions and gallery applications. Image definitions are the compute-gallery-image module,
# so a gallery and its images can have separate lifecycles. Standard: resources in main.tf only,
# "this" as the label.
#
# The resource group is passed by id (the rg module exports ids); its name is parsed from it with
# the azurerm provider function, so callers pass one id rather than a name and a subscription.
locals {
  resource_group_name = provider::azurerm::parse_resource_id(var.resource_group_id).resource_group_name
}

resource "azurerm_shared_image_gallery" "this" {
  name                = var.name
  resource_group_name = local.resource_group_name
  location            = var.location
  description         = var.description
  tags                = var.tags

  # A private gallery has no sharing block: Azure refuses any sharing block, Private included, unless
  # the subscription has the Microsoft.Compute/SIGSharing feature registered.
  dynamic "sharing" {
    for_each = try(var.sharing.permission, "Private") != "Private" ? [var.sharing] : []
    content {
      permission = sharing.value.permission

      dynamic "community_gallery" {
        for_each = sharing.value.community_gallery != null ? [sharing.value.community_gallery] : []
        content {
          eula            = community_gallery.value.eula
          prefix          = community_gallery.value.prefix
          publisher_email = community_gallery.value.publisher_email
          publisher_uri   = community_gallery.value.publisher_uri
        }
      }
    }
  }

  timeouts {
    create = var.timeouts.create
    read   = var.timeouts.read
    update = var.timeouts.update
    delete = var.timeouts.delete
  }
}
