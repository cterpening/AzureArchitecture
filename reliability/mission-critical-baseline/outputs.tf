output "resource_group_primary" {
  description = "Primary stamp resource group name"
  value       = azurerm_resource_group.primary.name
}

output "resource_group_secondary" {
  description = "Secondary stamp resource group name"
  value       = azurerm_resource_group.secondary.name
}

output "resource_group_global" {
  description = "Global resources resource group name"
  value       = azurerm_resource_group.global.name
}

output "front_door_endpoint_hostname" {
  description = "Front Door endpoint hostname"
  value       = azurerm_cdn_frontdoor_endpoint.main.host_name
}

output "aks_primary_id" {
  description = "Primary AKS cluster resource ID"
  value       = azurerm_kubernetes_cluster.primary.id
}

output "aks_secondary_id" {
  description = "Secondary AKS cluster resource ID"
  value       = azurerm_kubernetes_cluster.secondary.id
}

output "cosmos_db_endpoint" {
  description = "Cosmos DB endpoint URI"
  value       = azurerm_cosmosdb_account.main.endpoint
}

output "cosmos_db_primary_key" {
  description = "Cosmos DB primary key"
  value       = azurerm_cosmosdb_account.main.primary_key
  sensitive   = true
}

output "eventhub_namespace_connection_string" {
  description = "EventHub namespace primary connection string"
  value       = azurerm_eventhub_namespace.main.default_primary_connection_string
  sensitive   = true
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = one(azurerm_log_analytics_workspace.main[*].id)
}
