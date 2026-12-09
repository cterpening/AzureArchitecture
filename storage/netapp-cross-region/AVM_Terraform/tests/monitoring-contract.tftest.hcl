mock_provider "time" {}
mock_provider "random" {}
mock_provider "azapi" {}
mock_provider "azurerm" {
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = toset(keys(azurerm_monitor_diagnostic_setting.capacity_pool)) == toset(["primary", "secondary"]) && alltrue([for setting in azurerm_monitor_diagnostic_setting.capacity_pool : one(setting.metric).category == "AllMetrics"])
    error_message = "Unexpected diagnostic settings for default_monitoring."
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
    condition     = length(azurerm_monitor_diagnostic_setting.capacity_pool) == 0
    error_message = "Unexpected diagnostic settings for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
