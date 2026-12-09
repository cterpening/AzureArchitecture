mock_provider "azurerm" {
  mock_data "azurerm_client_config" { defaults = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" } }
  mock_data "azurerm_subscription" { defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001" } }
}
mock_provider "time" {}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "testab" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

variables {
  project_name = "avmtest"
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      length(module.hsm_main) == (var.deploy_managed_hsm ? 1 : 0) &&
      (var.deploy_managed_hsm ? module.hsm_main[0].name == "kvhsm${var.project_name}${local.resource_suffix}" : length(module.hsm_main) == 0) &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
    deploy_managed_hsm   = true
  }
  assert {
    condition = (
      length(module.hsm_main) == (var.deploy_managed_hsm ? 1 : 0) &&
      (var.deploy_managed_hsm ? module.hsm_main[0].name == "kvhsm${var.project_name}${local.resource_suffix}" : length(module.hsm_main) == 0) &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
  }
}
