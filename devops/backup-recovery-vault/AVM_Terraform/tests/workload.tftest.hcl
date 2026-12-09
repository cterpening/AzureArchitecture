mock_provider "azurerm" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

variables { project_name = "avmtest" }

run "default_vaults" {
  command = plan
  assert {
    condition = (
      module.vault_main.resource.body.sku.name == "Standard" &&
      module.vault_main.resource.body.properties.securitySettings.softDeleteSettings.softDeleteState == "Enabled" &&
      module.vault_main.resource.body.properties.redundancySettings.crossRegionRestore == "Enabled" &&
      module.vault_main.resource.body.identity.type == "SystemAssigned"
    )
    error_message = "The main vault must keep its SKU, soft delete, cross-region restore and identity settings."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow enable_monitoring."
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
      module.vault_main.resource.body.sku.name == "Standard" &&
      module.vault_main.resource.body.properties.securitySettings.softDeleteSettings.softDeleteState == "Enabled" &&
      module.vault_main.resource.body.properties.redundancySettings.crossRegionRestore == "Enabled" &&
      module.vault_main.resource.body.identity.type == "SystemAssigned"
    )
    error_message = "The main vault must keep its SKU, soft delete, cross-region restore and identity settings."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow enable_monitoring."
  }
}
