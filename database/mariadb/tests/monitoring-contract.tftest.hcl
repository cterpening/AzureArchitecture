mock_provider "azurerm" {}

variables {
  admin_password = "Mock-Test-Only-123!"
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      one(azurerm_monitor_diagnostic_setting.main[0].metric).category == "AllMetrics" &&
      one(azurerm_monitor_diagnostic_setting.main[0].metric).enabled
    )
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = azurerm_mariadb_server.main.version == var.mariadb_version && azurerm_mariadb_database.main.server_name == azurerm_mariadb_server.main.name
    error_message = "The MariaDB database must remain attached to the configured MariaDB server."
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
