mock_provider "azurerm" {}
mock_provider "azapi" {}

run "serverless_defaults" {
  command = plan

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1 && contains([for capability in azurerm_cosmosdb_account.main.capabilities : capability.name], "EnableServerless")
    error_message = "The default plan needs a serverless Cosmos account and one telemetry workspace."
  }
}

run "custom_retention" {
  command = plan
  variables { log_retention_days = 90 }

  assert {
    condition     = azurerm_log_analytics_workspace.main[0].retention_in_days == 90
    error_message = "The workspace must use the requested retention."
  }
}

run "without_monitoring" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.main) == 0 && contains([for capability in azurerm_cosmosdb_account.main.capabilities : capability.name], "EnableServerless")
    error_message = "Disabling monitoring should preserve the serverless workload."
  }
}
