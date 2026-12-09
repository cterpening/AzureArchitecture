mock_provider "azurerm" {}

run "default_monitoring" {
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
    condition     = azurerm_data_protection_backup_policy_blob_storage.main.operational_default_retention_duration == "P30D"
    error_message = "Operational blob backups must retain the original 30-day recovery window."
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
