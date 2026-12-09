mock_provider "azurerm" {}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(azurerm_user_assigned_identity.main) == 1 &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "allLogs" &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "Monitoring must provision the workspace and identity and export allLogs and AllMetrics."
  }
}

run "monitoring_opt_out" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_user_assigned_identity.main) == 0
    )
    error_message = "Disabling monitoring must omit the job's diagnostic setting, workspace and monitoring identity."
  }
}
