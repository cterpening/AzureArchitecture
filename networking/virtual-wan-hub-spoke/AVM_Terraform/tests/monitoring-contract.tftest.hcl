mock_provider "time" {}
mock_provider "modtm" {}
mock_provider "azapi" {
  mock_data "azapi_resource_action" {
    override_during = plan
    defaults = { output = { value = [
      { name = "eastus2", displayName = "East US 2", metadata = { geography = "United States", regionCategory = "Recommended", regionType = "Physical" } },
      { name = "eastus", displayName = "East US", metadata = { geography = "United States", regionCategory = "Recommended", regionType = "Physical" } }
    ] } }
  }
}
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

mock_provider "random" {}

variables {
  project_name = "audit"
}

run "default_monitoring" {
  command = plan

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

run "firewall_monitoring" {
  command = plan
  variables { deploy_firewall = true }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.firewall) == 1
    error_message = "The enabled hub firewall must send its diagnostics to the workload workspace."
  }
}
