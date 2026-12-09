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
      module.cluster_main.name == "aks-${var.workload}-${var.environment}" &&
      length(azurerm_monitor_diagnostic_setting.main) == (var.enable_monitoring ? 1 : 0) &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018"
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
      module.cluster_main.name == "aks-${var.workload}-${var.environment}" &&
      length(azurerm_monitor_diagnostic_setting.main) == (var.enable_monitoring ? 1 : 0) &&
      azurerm_log_analytics_workspace.main.sku == "PerGB2018"
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}
