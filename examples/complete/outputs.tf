output "gallery_id" {
  description = "The id of the gallery."
  value       = module.gallery.id
}

output "gallery_name" {
  description = "The name of the gallery."
  value       = module.gallery.name
}

output "gallery_unique_name" {
  description = "The unique name Azure gives the gallery."
  value       = module.gallery.unique_name
}
