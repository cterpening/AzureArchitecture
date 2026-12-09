output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aml_workspace_id" {
  value = module.ml_main.resource_id
}

output "aml_workspace_name" {
  value = module.ml_main.workspace.name
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main.id, null)
}
