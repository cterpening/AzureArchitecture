output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "backup_vault_id" {
  value = module.backup_main.resource_id
}

output "backup_vault_principal_id" {
  value = module.backup_main.identity_principal_id
}

output "blob_policy_id" {
  value = azurerm_data_protection_backup_policy_blob_storage.main.id
}
