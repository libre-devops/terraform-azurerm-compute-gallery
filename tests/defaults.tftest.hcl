# Plan-time tests for the module. The providers are mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

mock_provider "azapi" {}

variables {
  name              = "galldoukstst01"
  location          = "uksouth"
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-01"
}

run "creates_a_private_gallery" {
  command = plan

  assert {
    condition     = azurerm_shared_image_gallery.this.resource_group_name == "rg-ldo-uks-tst-01"
    error_message = "The resource group name should be parsed from resource_group_id."
  }

  assert {
    condition     = length(azurerm_shared_image_gallery.this.sharing) == 0
    error_message = "With no sharing input the gallery should have no sharing block (private)."
  }
}

run "shares_with_groups" {
  command = plan

  variables {
    sharing = { permission = "Groups" }
  }

  assert {
    condition     = azurerm_shared_image_gallery.this.sharing[0].permission == "Groups"
    error_message = "sharing.permission should reach the gallery."
  }

  assert {
    condition     = length(azurerm_shared_image_gallery.this.sharing[0].community_gallery) == 0
    error_message = "A Groups gallery should have no community_gallery block."
  }
}

run "community_gallery_details" {
  command = plan

  variables {
    sharing = {
      permission = "Community"
      community_gallery = {
        eula            = "https://example.com/eula"
        prefix          = "ldoimages"
        publisher_email = "images@example.com"
        publisher_uri   = "https://example.com"
      }
    }
  }

  assert {
    condition     = azurerm_shared_image_gallery.this.sharing[0].community_gallery[0].prefix == "ldoimages"
    error_message = "The community_gallery details should reach the gallery."
  }

  expect_failures = [check.community_gallery_is_public]
}

run "timeouts_reach_the_gallery" {
  command = plan

  variables {
    timeouts = { create = "45m" }
  }

  assert {
    condition     = azurerm_shared_image_gallery.this.timeouts.create == "45m"
    error_message = "A timeout set by the caller should reach the gallery."
  }
}

run "rejects_a_hyphenated_name" {
  command = plan

  variables {
    name = "gal-ldo-uks-tst-01"
  }

  expect_failures = [var.name]
}

run "community_needs_its_details" {
  command = plan

  variables {
    sharing = { permission = "Community" }
  }

  expect_failures = [var.sharing]
}

run "rejects_a_short_community_prefix" {
  command = plan

  variables {
    sharing = {
      permission = "Community"
      community_gallery = {
        eula            = "https://example.com/eula"
        prefix          = "ldo"
        publisher_email = "images@example.com"
        publisher_uri   = "https://example.com"
      }
    }
  }

  expect_failures = [var.sharing]
}

run "private_sharing_has_no_block" {
  command = plan

  variables {
    sharing = { permission = "Private" }
  }

  assert {
    condition     = length(azurerm_shared_image_gallery.this.sharing) == 0
    error_message = "Private sharing should give no sharing block, which would need the SIGSharing feature."
  }
}
