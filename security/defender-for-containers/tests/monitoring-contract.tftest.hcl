mock_provider "azurerm" {
}

variables { log_retention_days = 60 }

run "default_monitoring" {
  command = plan

  assert {
    condition     = azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 1 && azurerm_log_analytics_workspace.main.retention_in_days == 60 && length(azurerm_kubernetes_cluster.main.microsoft_defender) == 1
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && azurerm_log_analytics_workspace.main.retention_in_days == 60 && length(azurerm_kubernetes_cluster.main.microsoft_defender) == 1
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}
