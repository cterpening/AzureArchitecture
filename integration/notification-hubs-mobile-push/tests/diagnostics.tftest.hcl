mock_provider "azurerm" {}
mock_provider "random" {}

variables {
  project_name = "hubtest"
}

run "workspace_receives_hub_metrics" {
  command = plan

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.nhns_diag) == 0 &&
      length(azurerm_monitor_diagnostic_setting.hub_metrics) == 1 &&
      one(azurerm_monitor_diagnostic_setting.hub_metrics[0].enabled_metric).category == "AllMetrics" &&
      length(azurerm_monitor_diagnostic_setting.hub_metrics[0].enabled_log) == 0
    )
    error_message = "Default diagnostics must send only hub metrics to the workspace."
  }
}

run "namespace_logs_use_explicit_storage" {
  command = plan

  variables {
    namespace_log_storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/hubtestlogs"
  }

  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.nhns_diag[0].storage_account_id == var.namespace_log_storage_account_id &&
      azurerm_monitor_diagnostic_setting.nhns_diag[0].log_analytics_workspace_id == null &&
      length(azurerm_monitor_diagnostic_setting.nhns_diag[0].enabled_metric) == 0 &&
      one(azurerm_monitor_diagnostic_setting.nhns_diag[0].enabled_log).category == "OperationalLogs"
    )
    error_message = "Namespace operational logs require the supplied archive, without hub metrics."
  }
}

run "disabled_skips_both_exports" {
  command = plan

  variables {
    enable_monitoring                = false
    namespace_log_storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/hubtestlogs"
  }

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.nhns_diag) == 0 &&
      length(azurerm_monitor_diagnostic_setting.hub_metrics) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The monitoring opt-out must skip the workspace and both settings."
  }
}
