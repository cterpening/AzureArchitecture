output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "openai_endpoint" {
  description = "Endpoint URL for the Azure OpenAI service."
  value       = azurerm_cognitive_account.openai.endpoint
}

output "search_service_name" {
  description = "Name of the Azure AI Search service."
  value       = nonsensitive(module.search_main.resource.name)
}

output "cosmosdb_endpoint" {
  description = "Endpoint URL for the Cosmos DB account."
  value       = azurerm_cosmosdb_account.main.endpoint
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}
