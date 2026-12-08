output "resource_group_name" {
  description = "Name of the gaming backend resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "Resource ID of the gaming backend resource group"
  value       = azurerm_resource_group.main.id
}

output "aks_cluster_name" {
  description = "Name of the AKS game server cluster"
  value       = azurerm_kubernetes_cluster.main.name
}

output "aks_cluster_id" {
  description = "Resource ID of the AKS cluster"
  value       = azurerm_kubernetes_cluster.main.id
}

output "aks_kube_config" {
  description = "kubeconfig for the AKS cluster"
  value       = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive   = true
}

output "cosmos_account_name" {
  description = "Name of the Cosmos DB account"
  value       = azurerm_cosmosdb_account.main.name
}

output "cosmos_account_endpoint" {
  description = "Endpoint URI for the Cosmos DB account"
  value       = azurerm_cosmosdb_account.main.endpoint
}

output "redis_hostname" {
  description = "Hostname of the Redis Cache"
  value       = azurerm_redis_cache.main.hostname
}

output "redis_ssl_port" {
  description = "SSL port for the Redis Cache"
  value       = azurerm_redis_cache.main.ssl_port
}

output "eventhub_namespace_name" {
  description = "Name of the Event Hubs namespace"
  value       = azurerm_eventhub_namespace.main.name
}

output "eventhub_namespace_endpoint" {
  description = "Endpoint of the Event Hubs namespace"
  value       = azurerm_eventhub_namespace.main.default_primary_connection_string
  sensitive   = true
}

output "web_pubsub_hostname" {
  description = "Hostname of the Azure Web PubSub service (null when disabled)"
  value       = var.enable_web_pubsub ? azurerm_web_pubsub.main[0].hostname : null
}

output "storage_account_name" {
  description = "Name of the game assets storage account"
  value       = azurerm_storage_account.assets.name
}

output "storage_primary_blob_endpoint" {
  description = "Primary blob endpoint of the game assets storage account"
  value       = azurerm_storage_account.assets.primary_blob_endpoint
}

output "front_door_endpoint_hostname" {
  description = "Front Door endpoint hostname for game assets CDN (null when disabled)"
  value       = var.enable_front_door ? azurerm_cdn_frontdoor_endpoint.game_assets[0].host_name : null
}

output "apim_gateway_url" {
  description = "API Management gateway URL (null when disabled)"
  value       = var.enable_api_management ? azurerm_api_management.main[0].gateway_url : null
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "application_insights_connection_string" {
  description = "Application Insights connection string for game server SDK instrumentation"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

output "key_vault_uri" {
  description = "URI of the Key Vault holding all backend service credentials"
  value       = azurerm_key_vault.main.vault_uri
}
