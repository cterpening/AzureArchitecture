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
  project_name    = "avmtest"
  resource_suffix = "avm01"
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.function_main.name == "func-${var.project_name}-${var.environment}-${local.resource_suffix}" && module.function_main.resource.body.properties.httpsOnly == true
    error_message = "The function_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.plan_main.name == "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
    error_message = "The plan_main module must preserve the starter workload configuration."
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
    condition     = module.function_main.name == "func-${var.project_name}-${var.environment}-${local.resource_suffix}" && module.function_main.resource.body.properties.httpsOnly == true
    error_message = "The function_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = module.plan_main.name == "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
    error_message = "The plan_main module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
