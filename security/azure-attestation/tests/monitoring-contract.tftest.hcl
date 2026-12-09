mock_provider "azurerm" {}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(data.azurerm_monitor_diagnostic_categories.workload) == 1 &&
      one(azurerm_monitor_diagnostic_setting.main[0].enabled_log).category_group == "allLogs"
    )
    error_message = "Attestation must export logs and discover which metric categories Azure supports."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(data.azurerm_monitor_diagnostic_categories.workload) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0
    )
    error_message = "Disabling monitoring must remove the workspace, category lookup and diagnostic setting."
  }
}
