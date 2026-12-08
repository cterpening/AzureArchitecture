output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "storage_account_name" {
  description = "Name of the Data Lake Storage Gen2 account."
  value       = azurerm_storage_account.main.name
}

output "storage_account_id" {
  description = "Resource ID of the Data Lake Storage Gen2 account."
  value       = azurerm_storage_account.main.id
}

output "primary_dfs_endpoint" {
  description = "Primary DFS endpoint for the data lake."
  value       = azurerm_storage_account.main.primary_dfs_endpoint
}

output "container_names" {
  description = "Created logical data lake containers."
  value       = sort(keys(azurerm_storage_container.zones))
}

output "log_analytics_workspace_name" {
  description = "Log Analytics workspace name."
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

output "application_insights_name" {
  description = "Application Insights name."
  value       = one(azurerm_application_insights.main[*].name)
}

output "key_vault_name" {
  description = "Optional Key Vault name."
  value       = var.enable_key_vault ? azurerm_key_vault.main[0].name : null
}