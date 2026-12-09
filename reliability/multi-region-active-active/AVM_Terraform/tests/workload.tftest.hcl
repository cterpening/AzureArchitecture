mock_provider "azurerm" {
  mock_data "azurerm_client_config" { defaults = { tenant_id = "00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002" } }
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
      module.web_primary.name == "app-${var.workload}-primary-${var.environment}" &&
      module.web_secondary.name == "app-${var.workload}-secondary-${var.environment}" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The module must retain the starter workload identity, name and monitoring behavior."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition = (
      module.web_primary.name == "app-${var.workload}-primary-${var.environment}" &&
      module.web_secondary.name == "app-${var.workload}-secondary-${var.environment}" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The module must retain the starter workload identity, name and monitoring behavior."
  }
}
