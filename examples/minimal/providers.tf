provider "azurerm" {
  features {}

  # azurerm 5 registers no resource providers by default; name the ones this example needs.
  resource_providers_to_register = ["Microsoft.Compute"]

  storage_use_azuread = true
  use_oidc            = true
}
