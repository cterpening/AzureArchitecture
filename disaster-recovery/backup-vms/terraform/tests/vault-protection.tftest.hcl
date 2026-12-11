mock_provider "azurerm" {}

mock_provider "azapi" {}

override_resource {
  target          = azurerm_recovery_services_vault.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.RecoveryServices/vaults/test-main"
  }
}

run "vault_configuration_and_recovery_settings" {
  command = plan
  assert {
    condition = (
      data.azapi_resource.backup_config.parent_id == azurerm_recovery_services_vault.main.id &&
      one(azurerm_recovery_services_vault.main.identity).type == "SystemAssigned" &&
      one(azurerm_backup_policy_vm.daily.retention_daily).count == 30 &&
      one(azurerm_backup_policy_vm.daily.retention_weekly).count == 12 &&
      one(azurerm_backup_policy_vm.daily.retention_monthly).count == 12 &&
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
      data.azapi_resource.backup_config.type == "Microsoft.RecoveryServices/vaults/backupconfig@2024-04-01" &&
      data.azapi_resource.backup_config.name == "vaultconfig" &&
      toset(data.azapi_resource.backup_config.response_export_values) == toset(["properties.softDeleteFeatureState"]) &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Keep checking the vault backup configuration when monitoring is disabled."
  }
}
