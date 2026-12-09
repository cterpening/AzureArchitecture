mock_provider "azurerm" {}
mock_provider "azapi" {}

run "existing_lifecycle_account_only" {
  command = plan
  assert {
    condition     = azurerm_storage_account.main.allow_nested_items_to_be_public
    error_message = "The provider upgrade must preserve the account's existing allowance for container access policies."
  }

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "Transaction"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = length(azapi_resource.mainframe) == 0 && length(azurerm_role_assignment.mainframe_transfer) == 0
    error_message = "Archive storage and assignments must require explicit selection."
  }
}

run "binary_archive_isolated_from_expiry" {
  command = plan
  variables {
    mainframe_archive = {
      account_name = "archiveonlysample"
      principal_id = "00000000-0000-4000-8000-000000000001"
    }
  }
  assert {
    condition = (
      azapi_resource.mainframe[0].name == "archiveonlysample" &&
      !jsondecode(azapi_resource.mainframe[0].body).properties.allowSharedKeyAccess &&
      jsondecode(azapi_resource.mainframe_blobs[0].body).properties.isVersioningEnabled &&
      toset(keys(azapi_resource.mainframe_container)) == toset(["mainframe-raw", "mainframe-records"]) &&
      alltrue([for c in azapi_resource.mainframe_container : jsondecode(c.body).properties.publicAccess == "None"]) &&
      alltrue([for g in azurerm_role_assignment.mainframe_transfer : g.principal_id == var.mainframe_archive.principal_id && g.role_definition_name == "Storage Blob Data Contributor"])
    )
    error_message = "Keep binary and converted data private and grant access to the designated transfer identity."
  }
}

run "reject_reusing_original_account" {
  command = plan
  variables {
    mainframe_archive = {
      account_name = "ststlifecycledev"
      principal_id = "00000000-0000-4000-8000-000000000001"
    }
  }
  expect_failures = [azapi_resource.mainframe]
}
