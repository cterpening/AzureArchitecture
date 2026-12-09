mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults        = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "time" {}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      length(module.require_tags) == 0 &&
      length(module.waf_action_group) == (var.enable_monitoring ? 1 : 0) &&
      var.enable_monitoring ? module.waf_action_group[0].name == "ag-waf-${var.environment}" : true &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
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
      length(module.require_tags) == 0 &&
      length(module.waf_action_group) == (var.enable_monitoring ? 1 : 0) &&
      var.enable_monitoring ? module.waf_action_group[0].name == "ag-waf-${var.environment}" : true &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
