output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "synapse_workspace_id" {
  description = "Synapse workspace ID"
  value       = azurerm_synapse_workspace.main.id
}

output "synapse_workspace_url" {
  description = "Synapse workspace web URL"
  value       = "https://web.azuresynapse.net?workspace=${urlencode(azurerm_synapse_workspace.main.id)}"
}

output "storage_account_name" {
  description = "ADLS Gen2 storage account name"
  value       = azurerm_storage_account.main.name
}

output "storage_dfs_endpoint" {
  description = "ADLS Gen2 DFS endpoint"
  value       = azurerm_storage_account.main.primary_dfs_endpoint
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = azurerm_key_vault.main.vault_uri
}

output "identity_client_id" {
  description = "Managed identity client ID"
  value       = azurerm_user_assigned_identity.main.client_id
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = one(azurerm_log_analytics_workspace.main[*].id)
}

output "spark_pool_name" {
  description = "Spark pool name"
  value       = azurerm_synapse_spark_pool.main.name
}
