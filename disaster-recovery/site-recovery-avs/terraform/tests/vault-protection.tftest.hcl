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
      azurerm_recovery_services_vault.main.location == var.secondary_location &&
      azurerm_site_recovery_replication_policy.main.recovery_point_retention_in_minutes == 1440 &&
      azurerm_site_recovery_replication_policy.main.application_consistent_snapshot_frequency_in_minutes == 60 &&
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

run "one_group_for_both_regions" {
  command = plan
  assert {
    condition = (
      azurerm_resource_group.secondary.name == "rg-site-recovery-avs-${var.environment}" &&
      azurerm_site_recovery_fabric.primary.resource_group_name == azurerm_resource_group.secondary.name &&
      azurerm_site_recovery_fabric.secondary.resource_group_name == azurerm_resource_group.secondary.name &&
      azurerm_site_recovery_fabric.primary.location == var.location &&
      azurerm_site_recovery_fabric.secondary.location == var.secondary_location
    )
    error_message = "Keep a single resource group owner and both regional workloads."
  }
}
