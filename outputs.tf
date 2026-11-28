output "id" {
  description = "The id of the gallery."
  value       = azurerm_shared_image_gallery.this.id
}

output "location" {
  description = "The Azure region of the gallery."
  value       = azurerm_shared_image_gallery.this.location
}

output "name" {
  description = "The name of the gallery."
  value       = azurerm_shared_image_gallery.this.name
}

output "resource_group_name" {
  description = "The name of the gallery's resource group."
  value       = azurerm_shared_image_gallery.this.resource_group_name
}

output "tags" {
  description = "The tags on the gallery."
  value       = azurerm_shared_image_gallery.this.tags
}

output "unique_name" {
  description = "The unique name Azure gives the gallery, which community and shared galleries are addressed by."
  value       = azurerm_shared_image_gallery.this.unique_name
}
