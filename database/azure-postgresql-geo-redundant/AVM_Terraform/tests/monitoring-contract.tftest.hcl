mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  mock_data "azurerm_subscription" {
    defaults = {
      id              = "/subscriptions/00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
  mock_data "azurerm_policy_set_definition" {
    defaults = { id = "/providers/Microsoft.Authorization/policySetDefinitions/test" }
  }
}

variables {
  admin_password = "N_ceaV4KaR9MAUJjSAjwb5dlcNwCsvLWAa9!"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = azurerm_resource_group.primary.name != azurerm_resource_group.secondary.name
    error_message = "Separate resource groups require distinct names."
  }
  assert {
    condition     = module.pg_primary.name == "pg-primary-${var.environment}"
    error_message = "The published module must preserve the configured workload setting."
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
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}
