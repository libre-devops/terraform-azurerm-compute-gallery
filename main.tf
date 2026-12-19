# One Azure Compute Gallery (azurerm_shared_image_gallery), the container for image definitions,
# image versions and gallery applications. Image definitions are the compute-gallery-image module,
# so a gallery and its images can have separate lifecycles. Standard: resources in main.tf only,
# "this" as the label.
#
# The resource group is passed by id (the rg module exports ids); its name is parsed from it with
# the azurerm provider function, so callers pass one id rather than a name and a subscription.
locals {
  resource_group_name = provider::azurerm::parse_resource_id(var.resource_group_id).resource_group_name

  # The identity the azapi PATCH below sets. Opt-in: unset or type "None" means no PATCH, so the
  # gallery's identity is left as it is.
  identity = try(var.identity.type, "None") == "None" ? null : {
    type         = var.identity.type
    identity_ids = coalesce(var.identity.identity_ids, [])
  }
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

# The gallery's managed identity. ARM takes one on Microsoft.Compute/galleries from api-version
# 2024-03-03, and azurerm 5.16.0 has no identity block for it, so it is set with this azapi call:
#   - a PATCH (Galleries_Update) carrying only identity, the lightest call; GalleryUpdate takes
#     identity, and ARM answers with a Location header that azapi polls;
#   - an action, not azapi_update_resource, so the body is sent as written and never filtered
#     through azapi's embedded schema. The cost is drift detection: an identity removed outside
#     Terraform does not show in a plan.
# The gallery spells the combined type with a space, as azurerm does: "SystemAssigned, UserAssigned".
# azurerm 5.16.0 updates a gallery by reading it at api-version 2022-03-03, which has no identity,
# and PUTting that model back, so an azurerm update may remove the identity. replace_triggered_by on
# the gallery runs the PATCH again after every update or replacement, in the same apply.
resource "azapi_resource_action" "gallery_identity" {
  count = local.identity == null ? 0 : 1

  type        = "Microsoft.Compute/galleries@${var.gallery_api_version}"
  resource_id = azurerm_shared_image_gallery.this.id
  method      = "PATCH"

  body = {
    identity = merge(
      { type = local.identity.type },
      length(local.identity.identity_ids) > 0 ? { userAssignedIdentities = { for id in local.identity.identity_ids : id => {} } } : {},
    )
  }

  response_export_values = {
    principal_id = "identity.principalId"
  }

  timeouts {
    create = var.timeouts.create
    read   = var.timeouts.read
    update = var.timeouts.update
    delete = var.timeouts.delete
  }

  lifecycle {
    replace_triggered_by = [azurerm_shared_image_gallery.this]
  }
}
