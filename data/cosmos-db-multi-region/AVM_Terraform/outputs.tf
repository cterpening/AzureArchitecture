output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "cosmos_account_id" {
  description = "Cosmos DB account ID"
  value       = module.cosmos_main.resource_id
}

output "cosmos_endpoint" {
  description = "Cosmos DB endpoint"
  value       = module.cosmos_main.endpoint
}

output "cosmos_account_name" {
  description = "Cosmos DB account name"
  value       = module.cosmos_main.name
}

output "cosmos_primary_key" {
  description = "Cosmos DB primary key"
  value       = module.cosmos_main.cosmosdb_keys.primary_key
  sensitive   = true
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
