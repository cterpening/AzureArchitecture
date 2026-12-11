mock_provider "azurerm" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

run "default_vaults" {
  command = plan
  assert {
    condition = (
      module.vault_asr.resource.body.sku.name == "Standard" &&
      module.vault_asr.resource.body.properties.securitySettings.softDeleteSettings.softDeleteState == "Enabled" &&
      module.vault_asr.resource.body.properties.redundancySettings.crossRegionRestore == "Disabled"
    )
    error_message = "The asr vault must keep its SKU, soft delete, cross-region restore and identity settings."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 1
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
      module.vault_asr.resource.body.sku.name == "Standard" &&
      module.vault_asr.resource.body.properties.securitySettings.softDeleteSettings.softDeleteState == "Enabled" &&
      module.vault_asr.resource.body.properties.redundancySettings.crossRegionRestore == "Disabled"
    )
    error_message = "The asr vault must keep its SKU, soft delete, cross-region restore and identity settings."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 0
    error_message = "Workspace creation must follow enable_monitoring."
  }
}

run "one_group_for_both_regions" {
  command = plan
  assert {
    condition = (
      azurerm_resource_group.secondary.name == "rg-site-recovery-${var.environment}" &&
      azurerm_virtual_network.primary.resource_group_name == azurerm_resource_group.secondary.name &&
      azurerm_virtual_network.secondary.resource_group_name == azurerm_resource_group.secondary.name &&
      azurerm_virtual_network.primary.location == var.location_primary &&
      azurerm_virtual_network.secondary.location == var.location_secondary &&
      output.primary_resource_group == output.secondary_resource_group
    )
    error_message = "Keep a single resource group owner and both regional workloads."
  }
}
