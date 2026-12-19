# Every output that hands the gallery on waits for the identity PATCH as well as for the gallery, so
# an image definition or anything else created against the gallery starts only after the module has
# finished writing to it.
output "id" {
  description = "The id of the gallery."
  value       = azurerm_shared_image_gallery.this.id
  depends_on  = [azapi_resource_action.gallery_identity]
}

output "identity_principal_id" {
  description = "The principal id of the gallery's system-assigned identity, as returned by the module's azapi identity PATCH (null where the gallery has no system-assigned identity: identity unset, None or UserAssigned only)."
  value       = strcontains(try(local.identity.type, "None"), "SystemAssigned") ? try(azapi_resource_action.gallery_identity[0].output.principal_id, null) : null
}

output "location" {
  description = "The Azure region of the gallery."
  value       = azurerm_shared_image_gallery.this.location
  depends_on  = [azapi_resource_action.gallery_identity]
}

output "name" {
  description = "The name of the gallery."
  value       = azurerm_shared_image_gallery.this.name
  depends_on  = [azapi_resource_action.gallery_identity]
}

output "resource_group_name" {
  description = "The name of the gallery's resource group."
  value       = azurerm_shared_image_gallery.this.resource_group_name
  depends_on  = [azapi_resource_action.gallery_identity]
}

output "tags" {
  description = "The tags on the gallery."
  value       = azurerm_shared_image_gallery.this.tags
  depends_on  = [azapi_resource_action.gallery_identity]
}

output "unique_name" {
  description = "The unique name Azure gives the gallery, which community and shared galleries are addressed by."
  value       = azurerm_shared_image_gallery.this.unique_name
  depends_on  = [azapi_resource_action.gallery_identity]
}
