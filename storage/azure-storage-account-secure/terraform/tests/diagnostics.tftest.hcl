mock_provider "azurerm" {}

run "account_metrics_and_service_logs" {
  command = plan

  assert {
    condition = (
      azurerm_log_analytics_workspace.main[0].retention_in_days == var.log_retention_days &&
      length(azurerm_monitor_diagnostic_setting.main[0].enabled_log) == 0 &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "Transaction" &&
      toset(keys(azurerm_monitor_diagnostic_setting.storage_service)) == toset(["blobServices", "fileServices", "queueServices", "tableServices"]) &&
      alltrue([for setting in azurerm_monitor_diagnostic_setting.storage_service :
        toset([for log in setting.enabled_log : log.category]) == toset(["StorageRead", "StorageWrite", "StorageDelete"])
      ])
    )
    error_message = "Account diagnostics must export Transaction metrics and the four service endpoints must export read, write and delete logs."
  }
}

run "monitoring_disabled" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.storage_service) == 0
    )
    error_message = "Disabling monitoring must remove the workspace and both account and service-level settings."
  }
}
