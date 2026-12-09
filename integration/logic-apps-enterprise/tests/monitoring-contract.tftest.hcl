mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}

variables {
  project_name = "audit"
}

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
