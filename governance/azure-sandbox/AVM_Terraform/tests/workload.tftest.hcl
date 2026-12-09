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

run "default_workload" {
  command = plan
  assert {
    condition = (
      length(module.nat_workload) == (var.modules.linux_workload ? 1 : 0) &&
      (var.modules.linux_workload ? module.nat_workload[0].resource.name == "nat-${var.prefix}" : length(module.nat_workload) == 0) &&
      length(azurerm_log_analytics_workspace.sandbox) == 1
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
    modules              = { application_network = true, bastion = true, linux_jumpbox = true, linux_workload = true, ssh_public_key = file("tests/fixture.pub") }
  }
  assert {
    condition = (
      length(module.nat_workload) == (var.modules.linux_workload ? 1 : 0) &&
      (var.modules.linux_workload ? module.nat_workload[0].resource.name == "nat-${var.prefix}" : length(module.nat_workload) == 0) &&
      length(azurerm_log_analytics_workspace.sandbox) == 0
    )
    error_message = "The workload must preserve its configuration and honor the monitoring toggle."
  }
}
