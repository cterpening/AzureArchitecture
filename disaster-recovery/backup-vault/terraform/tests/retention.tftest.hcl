mock_provider "azurerm" {
  mock_resource "azurerm_data_protection_backup_vault" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-backup/providers/Microsoft.DataProtection/backupVaults/bvault-dev" }
  }
}

run "operational_blob_retention" {
  command = plan

  assert {
    condition = (
      azurerm_data_protection_backup_policy_blob_storage.main.name == "bkpol-blobs-dev" &&
      azurerm_data_protection_backup_policy_blob_storage.main.vault_id == azurerm_data_protection_backup_vault.main.id &&
      azurerm_data_protection_backup_policy_blob_storage.main.operational_default_retention_duration == "P30D" &&
      azurerm_data_protection_backup_policy_blob_storage.main.vault_default_retention_duration == null &&
      length(coalesce(azurerm_data_protection_backup_policy_blob_storage.main.backup_repeating_time_intervals, [])) == 0 &&
      length(azurerm_data_protection_backup_policy_blob_storage.main.retention_rule) == 0
    )
    error_message = "Keep the existing vault and operational blob policy with 30 days of retention and no vaulted schedule."
  }

  assert {
    condition = (
      azurerm_data_protection_backup_vault.main.redundancy == "GeoRedundant" &&
      azurerm_data_protection_backup_vault.main.datastore_type == "VaultStore" &&
      one(azurerm_data_protection_backup_vault.main.identity).type == "SystemAssigned" &&
      one(azurerm_log_analytics_workspace.main).retention_in_days == 30 &&
      one(azurerm_monitor_diagnostic_setting.main).target_resource_id == azurerm_data_protection_backup_vault.main.id
    )
    error_message = "Preserve the geo-redundant vault, managed identity and default diagnostic route."
  }
}

run "retention_without_monitoring" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition = (
      azurerm_data_protection_backup_policy_blob_storage.main.operational_default_retention_duration == "P30D" &&
      azurerm_data_protection_backup_policy_blob_storage.main.vault_id == azurerm_data_protection_backup_vault.main.id &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.main) == 0
    )
    error_message = "The operational retention rule and policy binding must survive the monitoring opt-out."
  }
}
