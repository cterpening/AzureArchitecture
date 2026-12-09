mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}
mock_provider "time" {}

variables {
  project_name         = "avmtest"
  resource_suffix      = "avm01"
  synapse_sql_password = "Local-Fixture-4!Only"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.synapse_main.name == "syn-${var.project_name}-${local.resource_suffix}"
    error_message = "The synapse_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cosmos_main.consistency_policy.consistency_level == "Session" && module.cosmos_main.local_authentication_disabled == false
    error_message = "The cosmos_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.synapse_main.name == "syn-${var.project_name}-${local.resource_suffix}"
    error_message = "The synapse_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.cosmos_main.consistency_policy.consistency_level == "Session" && module.cosmos_main.local_authentication_disabled == false
    error_message = "The cosmos_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
