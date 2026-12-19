# Plan-time tests for the gallery identity PATCH (azapi_resource_action), with both providers
# mocked. azurerm has no identity block for a gallery, so the module adds the identity with an azapi
# PATCH, and only when identity asks for one: unset means no identity.

mock_provider "azurerm" {}

mock_provider "azapi" {}

variables {
  name              = "galldoukstst01"
  location          = "uksouth"
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-01"
}

run "identity_unset_adds_no_patch" {
  command = plan

  assert {
    condition     = length(azapi_resource_action.gallery_identity) == 0
    error_message = "An unset identity should add no identity PATCH."
  }

  assert {
    condition     = output.identity_principal_id == null
    error_message = "A gallery with no identity should have a null principal id."
  }
}

run "identity_none_adds_no_patch" {
  command = plan

  variables {
    identity = { type = "None" }
  }

  assert {
    condition     = length(azapi_resource_action.gallery_identity) == 0
    error_message = "identity = { type = \"None\" } should add no identity PATCH."
  }

  assert {
    condition     = output.identity_principal_id == null
    error_message = "A gallery with identity.type = None should have a null principal id."
  }
}

run "system_assigned_patches_identity_only" {
  command = plan

  variables {
    identity = { type = "SystemAssigned" }
  }

  assert {
    condition     = azapi_resource_action.gallery_identity[0].body == { identity = { type = "SystemAssigned" } }
    error_message = "A SystemAssigned body should be exactly identity.type = SystemAssigned, with no userAssignedIdentities."
  }

  assert {
    condition     = azapi_resource_action.gallery_identity[0].type == "Microsoft.Compute/galleries@2024-03-03"
    error_message = "The PATCH should use the gallery api-version 2024-03-03 by default."
  }

  # A PATCH sends only identity, where a PUT would resend the whole gallery.
  assert {
    condition     = azapi_resource_action.gallery_identity[0].method == "PATCH"
    error_message = "The identity call should be a PATCH."
  }
}

run "user_assigned_passes_identity_ids" {
  command = plan

  variables {
    identity = {
      type         = "UserAssigned"
      identity_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-01/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ldo-uks-tst-01"]
    }
  }

  assert {
    condition = azapi_resource_action.gallery_identity[0].body == {
      identity = {
        type = "UserAssigned"
        userAssignedIdentities = {
          "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-01/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ldo-uks-tst-01" = {}
        }
      }
    }
    error_message = "A UserAssigned identity should pass through as identity.type and identity.userAssignedIdentities."
  }

  assert {
    condition     = output.identity_principal_id == null
    error_message = "A user-assigned-only gallery has no system identity, so its principal id should be null."
  }
}

# The gallery's schema spells the combined type with a space, as azurerm does.
run "combined_type_keeps_its_space" {
  command = plan

  variables {
    identity = {
      type         = "SystemAssigned, UserAssigned"
      identity_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-01/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ldo-uks-tst-01"]
    }
  }

  assert {
    condition     = azapi_resource_action.gallery_identity[0].body.identity.type == "SystemAssigned, UserAssigned"
    error_message = "The combined identity type should reach the gallery as \"SystemAssigned, UserAssigned\"."
  }
}

run "api_version_reaches_the_patch" {
  command = plan

  variables {
    identity            = { type = "SystemAssigned" }
    gallery_api_version = "2025-03-03"
  }

  assert {
    condition     = azapi_resource_action.gallery_identity[0].type == "Microsoft.Compute/galleries@2025-03-03"
    error_message = "gallery_api_version should set the PATCH's api-version."
  }
}

run "rejects_user_assigned_without_identity_ids" {
  command = plan

  variables {
    identity = { type = "UserAssigned" }
  }

  expect_failures = [var.identity]
}

run "rejects_identity_ids_with_system_assigned" {
  command = plan

  variables {
    identity = {
      type         = "SystemAssigned"
      identity_ids = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-01/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ldo-uks-tst-01"]
    }
  }

  expect_failures = [var.identity]
}

run "rejects_an_unknown_identity_type" {
  command = plan

  variables {
    identity = { type = "Workload" }
  }

  expect_failures = [var.identity]
}

run "rejects_a_malformed_api_version" {
  command = plan

  variables {
    gallery_api_version = "latest"
  }

  expect_failures = [var.gallery_api_version]
}
