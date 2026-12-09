mock_provider "azurerm" {}

run "default_monitoring" {
  command = plan

  assert {
    condition     = azurerm_logic_app_standard.main.client_certificate_mode == "Optional"
    error_message = "Existing webhook clients must be able to connect without presenting a client certificate."
  }

  assert {
    condition     = azurerm_logic_app_standard.main.app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet"
    error_message = "Azure Logic Apps Standard requires the deployed dotnet workflow host."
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
    condition     = azurerm_logic_app_standard.main.app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet"
    error_message = "Azure Logic Apps Standard requires the deployed dotnet workflow host."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
