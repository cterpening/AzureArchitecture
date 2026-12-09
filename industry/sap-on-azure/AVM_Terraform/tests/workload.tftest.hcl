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
  project_name         = "avmtest"
  sap_sid              = "PRD"
  admin_ssh_public_key = file("../../../scripts/fixtures/terraform-test.pub")
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      length(module.lb_ascs) == (var.enable_ha ? 1 : 0) &&
      (var.enable_ha ? module.lb_ascs[0].name == local.ilb_ascs_name : length(module.lb_ascs) == 0) &&
      length(module.lb_hana) == (var.enable_ha ? 1 : 0) &&
      (var.enable_ha ? module.lb_hana[0].name == local.ilb_hana_name : length(module.lb_hana) == 0) &&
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
    enable_ha            = false
  }
  assert {
    condition = (
      length(module.lb_ascs) == (var.enable_ha ? 1 : 0) &&
      (var.enable_ha ? module.lb_ascs[0].name == local.ilb_ascs_name : length(module.lb_ascs) == 0) &&
      length(module.lb_hana) == (var.enable_ha ? 1 : 0) &&
      (var.enable_ha ? module.lb_hana[0].name == local.ilb_hana_name : length(module.lb_hana) == 0) &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
  }
}
