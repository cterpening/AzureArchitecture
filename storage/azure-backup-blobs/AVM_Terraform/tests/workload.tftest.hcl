mock_provider "azurerm" {
  mock_data "azurerm_client_config" { defaults = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" } }
  mock_data "azurerm_subscription" { defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001" } }
}
mock_provider "time" {}
mock_provider "random" {

}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "modtm" {}

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.backup_main.backup_vault_name == "bvault-blobs-${var.environment}" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The backup workload must preserve its selected configuration and honor the monitoring toggle."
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
      module.backup_main.backup_vault_name == "bvault-blobs-${var.environment}" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The backup workload must preserve its selected configuration and honor the monitoring toggle."
  }
}
