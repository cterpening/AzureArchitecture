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
  apim_publisher_email = "audit@example.org"
  apim_publisher_name  = "Audit"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }

  assert {
    condition     = length(azurerm_api_management_logger.main) == 1
    error_message = "Unexpected monitoring dependencies in default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }

  assert {
    condition     = length(azurerm_api_management_logger.main) == 0
    error_message = "Unexpected monitoring dependencies in monitoring_opt_out."
  }
}
