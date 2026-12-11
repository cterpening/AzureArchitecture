mock_provider "azurerm" {}

mock_provider "azapi" {}

mock_provider "random" {}

variables {
  project_name    = "vaultcheck"
  resource_suffix = "audit"
}

override_resource {
  target          = azurerm_recovery_services_vault.primary
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.RecoveryServices/vaults/test-primary"
  }
}

override_resource {
  target          = azurerm_recovery_services_vault.dr
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.RecoveryServices/vaults/test-dr"
  }
}

run "vault_configuration_and_recovery_settings" {
  command = plan
  assert {
    condition = (
      data.azapi_resource.backup_config["primary"].parent_id == azurerm_recovery_services_vault.primary.id &&
      data.azapi_resource.backup_config["dr"].parent_id == azurerm_recovery_services_vault.dr.id &&
      azurerm_backup_policy_vm.daily.retention_daily[0].count == var.backup_retention_days &&
      azurerm_recovery_services_vault.primary.location == var.location &&
      azurerm_recovery_services_vault.dr.location == var.dr_location &&
      one(azurerm_recovery_services_vault.primary.identity).type == "SystemAssigned" &&
      one(azurerm_recovery_services_vault.dr.identity).type == "SystemAssigned" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "Check the vault IDs, recovery settings and default monitoring."
  }
}

run "vault_checks_without_monitoring" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition = (
      data.azapi_resource.backup_config["primary"].type == "Microsoft.RecoveryServices/vaults/backupconfig@2024-04-01" &&
      data.azapi_resource.backup_config["primary"].name == "vaultconfig" &&
      toset(data.azapi_resource.backup_config["primary"].response_export_values) == toset(["properties.softDeleteFeatureState"]) &&
      data.azapi_resource.backup_config["dr"].type == "Microsoft.RecoveryServices/vaults/backupconfig@2024-04-01" &&
      data.azapi_resource.backup_config["dr"].name == "vaultconfig" &&
      toset(data.azapi_resource.backup_config["dr"].response_export_values) == toset(["properties.softDeleteFeatureState"]) &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Keep checking the vault backup configuration when monitoring is disabled."
  }
}
