output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "backup_vault_id" {
  value = azurerm_data_protection_backup_vault.main.id
}

output "backup_vault_principal_id" {
  value = azurerm_data_protection_backup_vault.main.identity[0].principal_id
}

output "blob_policy_id" {
  value = azurerm_data_protection_backup_policy_blob_storage.main.id
}