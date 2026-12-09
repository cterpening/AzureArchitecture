output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "openai_endpoint" {
  description = "Azure OpenAI endpoint"
  value       = module.cognitive_openai.endpoint
}

output "ai_search_endpoint" {
  description = "Azure AI Search endpoint"
  value       = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
}

output "ai_search_name" {
  description = "Azure AI Search service name"
  value       = nonsensitive(module.search_main.resource.name)
}

output "storage_account_name" {
  description = "Storage account name"
  value       = azurerm_storage_account.main.name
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
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "function_app_url" {
  description = "RAG orchestrator function app URL (if deployed)"
  value       = var.deploy_function_app ? "https://${azurerm_linux_function_app.rag[0].default_hostname}" : null
}

output "app_insights_connection_string" {
  description = "Application Insights connection string"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}
