variable "description" {
  description = "A description of the gallery."
  type        = string
  default     = null
}

variable "location" {
  description = "The Azure region for the gallery, for example uksouth."
  type        = string
}

variable "name" {
  description = <<-EOT
    The gallery name: 1 to 80 letters, digits, underscores and periods, starting and ending with a
    letter or digit. Gallery names cannot contain hyphens.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9]([A-Za-z0-9_.]{0,78}[A-Za-z0-9])?$", var.name))
    error_message = "name must be 1 to 80 letters, digits, underscores and periods, and must start and end with a letter or digit."
  }
}

variable "resource_group_id" {
  description = "The id of the resource group for the gallery (the rg module's ids output). The name is parsed from it."
  type        = string

  validation {
    condition     = can(provider::azurerm::parse_resource_id(var.resource_group_id))
    error_message = "resource_group_id must be a resource group id, /subscriptions/<id>/resourceGroups/<name>."
  }
}

variable "sharing" {
  description = <<-EOT
    How the gallery is shared. Omit it (null), or set permission = "Private", for a private gallery
    shared only through Azure RBAC: either way the gallery gets no sharing block, since Azure refuses
    one, even Private, unless the subscription has the Microsoft.Compute/SIGSharing feature
    registered. Groups shares it with chosen subscriptions or tenants and Community makes it a public
    community gallery (which needs the community_gallery details); both need that feature. Changing
    it replaces the gallery.
  EOT
  type = object({
    permission = string
    community_gallery = optional(object({
      eula            = string
      prefix          = string
      publisher_email = string
      publisher_uri   = string
    }))
  })
  default = null

  validation {
    condition     = var.sharing == null || contains(["Private", "Groups", "Community"], try(var.sharing.permission, ""))
    error_message = "sharing.permission must be Private, Groups or Community."
  }

  validation {
    condition     = var.sharing == null || ((try(var.sharing.permission, "") == "Community") == (try(var.sharing.community_gallery, null) != null))
    error_message = "sharing.community_gallery is required when sharing.permission is Community, and only then."
  }

  validation {
    condition     = try(var.sharing.community_gallery, null) == null || can(regex("^[A-Za-z0-9]{5,16}$", var.sharing.community_gallery.prefix))
    error_message = "sharing.community_gallery.prefix must be 5 to 16 letters and digits."
  }
}

variable "tags" {
  description = "Tags for the gallery."
  type        = map(string)
  default     = {}
}

variable "timeouts" {
  description = "Timeouts for the gallery's create, read, update and delete operations, for example 30m. Unset keys use the provider's defaults."
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = {}
}
