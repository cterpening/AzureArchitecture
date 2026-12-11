mock_provider "azurerm" {}

override_resource {
  target          = azurerm_storage_account.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/storagetest" }
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = length(azurerm_private_endpoint.main) == 0 && azurerm_storage_sync.main.incoming_traffic_policy == "AllowAllTraffic"
    error_message = "The default deployment must preserve the original client access path."
  }

  assert {
    condition     = azurerm_storage_account.main.allow_nested_items_to_be_public
    error_message = "The provider upgrade must preserve the account's existing allowance for container access policies."
  }

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition = (
      azurerm_storage_share.main.storage_account_id == azurerm_storage_account.main.id &&
      azurerm_storage_share.main.quota == 50 &&
      azurerm_storage_sync_cloud_endpoint.main.file_share_name == azurerm_storage_share.main.name
    )
    error_message = "The sync endpoint must use the same 50 GiB share in the selected storage account."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Disabling monitoring must remove the diagnostic settings."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
