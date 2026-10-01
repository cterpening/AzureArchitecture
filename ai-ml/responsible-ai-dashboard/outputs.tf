output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aml_workspace_id" {
  value = azurerm_machine_learning_workspace.main.id
}

output "aml_workspace_name" {
  value = azurerm_machine_learning_workspace.main.name
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}