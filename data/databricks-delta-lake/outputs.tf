output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "databricks_workspace_id" {
  value = azurerm_databricks_workspace.main.id
}

output "databricks_workspace_url" {
  value = azurerm_databricks_workspace.main.workspace_url
}

output "delta_storage_account_name" {
  value = azurerm_storage_account.delta.name
}

output "delta_storage_dfs_endpoint" {
  value = azurerm_storage_account.delta.primary_dfs_endpoint
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}