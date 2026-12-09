mock_provider "azurerm" {}
mock_provider "time" {}
mock_provider "random" {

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
      module.netapp_primary.name == "anf-primary-${var.environment}" &&
      module.netapp_secondary.name == "anf-secondary-${var.environment}" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The netapp workload must preserve its selected configuration and honor the monitoring toggle."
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
      module.netapp_primary.name == "anf-primary-${var.environment}" &&
      module.netapp_secondary.name == "anf-secondary-${var.environment}" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The netapp workload must preserve its selected configuration and honor the monitoring toggle."
  }
}
