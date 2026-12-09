mock_provider "time" {}
mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {}

run "default_monitoring" {
  command = plan

  assert {
    condition     = local.workflow_main_app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet"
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
    condition     = local.workflow_main_app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet"
    error_message = "Azure Logic Apps Standard requires the deployed dotnet workflow host."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
