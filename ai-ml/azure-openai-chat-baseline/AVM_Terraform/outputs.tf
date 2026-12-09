# Resource Group
output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_location" {
  description = "Location of the resource group"
  value       = azurerm_resource_group.main.location
}

# Azure OpenAI
output "openai_endpoint" {
  description = "Azure OpenAI endpoint URL"
  value       = azurerm_cognitive_account.openai.endpoint
}

output "openai_name" {
  description = "Azure OpenAI service name"
  value       = azurerm_cognitive_account.openai.name
}

output "gpt_deployment_name" {
  description = "GPT model deployment name"
  value       = azurerm_cognitive_deployment.gpt4.name
}

output "embedding_deployment_name" {
  description = "Embedding model deployment name"
  value       = azurerm_cognitive_deployment.embedding.name
}

# Cognitive Search
output "search_endpoint" {
  description = "Azure Cognitive Search endpoint URL"
  value       = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
}

output "search_name" {
  description = "Azure Cognitive Search service name"
  value       = nonsensitive(module.search_main.resource.name)
}

# Cosmos DB
output "cosmos_endpoint" {
  description = "Cosmos DB endpoint URL"
  value       = azurerm_cosmosdb_account.main.endpoint
}

output "cosmos_database_name" {
  description = "Cosmos DB database name"
  value       = azurerm_cosmosdb_sql_database.main.name
}

output "cosmos_sessions_container" {
  description = "Cosmos DB sessions container name"
  value       = azurerm_cosmosdb_sql_container.sessions.name
}

output "cosmos_messages_container" {
  description = "Cosmos DB messages container name"
  value       = azurerm_cosmosdb_sql_container.messages.name
}

# Storage Account
output "storage_account_name" {
  description = "Storage account name"
  value       = azurerm_storage_account.main.name
}

output "storage_documents_container" {
  description = "Storage container name for documents"
  value       = azurerm_storage_container.documents.name
}

# App Service
output "app_service_name" {
  description = "App Service name"
  value       = azurerm_linux_web_app.main.name
}

output "app_service_url" {
  description = "App Service default URL"
  value       = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "app_service_principal_id" {
  description = "App Service managed identity principal ID"
  value       = azurerm_linux_web_app.main.identity[0].principal_id
}

# Key Vault
output "key_vault_name" {
  description = "Key Vault name"
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = azurerm_key_vault.main.vault_uri
}

# Application Insights
output "application_insights_name" {
  description = "Application Insights name"
  value       = one(azurerm_application_insights.main[*].name)
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Application Insights connection string"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

# Log Analytics
output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "log_analytics_workspace_name" {
  description = "Log Analytics workspace name"
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

# Content Safety (if enabled)
output "content_safety_endpoint" {
  description = "Azure Content Safety endpoint URL"
  value       = var.enable_content_safety ? azurerm_cognitive_account.content_safety[0].endpoint : null
}

output "content_safety_name" {
  description = "Azure Content Safety service name"
  value       = var.enable_content_safety ? azurerm_cognitive_account.content_safety[0].name : null
}

# Networking (if enabled)
output "vnet_name" {
  description = "Virtual Network name"
  value       = var.enable_private_endpoints ? azurerm_virtual_network.main[0].name : null
}

output "vnet_id" {
  description = "Virtual Network ID"
  value       = var.enable_private_endpoints ? azurerm_virtual_network.main[0].id : null
}

# Deployment Information
output "deployment_instructions" {
  description = "Next steps for deployment"
  value       = <<-EOT
    Azure OpenAI Chat Baseline deployed successfully!
    
    Next steps:
    1. Deploy the chat application code to App Service: ${azurerm_linux_web_app.main.name}
    2. Upload documents to storage container: ${azurerm_storage_container.documents.name}
    3. Create and configure the search index in: ${nonsensitive(module.search_main.resource.name)}
    4. Access the application at: https://${azurerm_linux_web_app.main.default_hostname}
    5. Monitor the application in Application Insights: ${coalesce(one(azurerm_application_insights.main[*].name), "disabled")}
    
    For detailed instructions, see the README.md and examples/ directory.
  EOT
}
