policytest {
  targets = ["compute_gallery.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_shared_image_gallery" "module_defaults" {
  attrs = {
    sharing = []
  }
}

resource "azurerm_shared_image_gallery" "private" {
  attrs = {
    sharing = [{ permission = "Private" }]
  }
}

# Shared with chosen subscriptions or tenants.
resource "azurerm_shared_image_gallery" "shared_with_groups" {
  attrs = {
    sharing = [{ permission = "Groups" }]
  }
}

resource "azurerm_shared_image_gallery" "community" {
  expect_failure = true
  attrs = {
    sharing = [{ permission = "Community" }]
  }
}
