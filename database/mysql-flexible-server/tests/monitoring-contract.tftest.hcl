mock_provider "azurerm" {}

mock_provider "random" {}

variables {
  admin_password = "Mock-Test-Only-123!"
  project_name   = "audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.mysql[0].enabled_metric).category == "AllMetrics"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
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
    condition     = length(azurerm_monitor_diagnostic_setting.mysql) == 0
    error_message = "Disabling monitoring must remove the diagnostic settings."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
