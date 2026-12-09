output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "ai_hub_id" {
  description = "Azure AI Hub resource ID"
  value       = azurerm_machine_learning_workspace.hub.id
}

output "ai_hub_name" {
  description = "Azure AI Hub name"
  value       = azurerm_machine_learning_workspace.hub.name
}

output "ai_project_id" {
  description = "Azure AI Project resource ID"
  value       = azurerm_machine_learning_workspace.project.id
}

output "openai_endpoint" {
  description = "Azure OpenAI endpoint"
  value       = module.cognitive_openai.endpoint
}

output "ai_search_name" {
  description = "Azure AI Search service name"
  value       = nonsensitive(module.search_main.resource.name)
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = azurerm_key_vault.main.vault_uri
}

output "storage_account_name" {
  description = "Storage account name"
  value       = azurerm_storage_account.main.name
}

output "app_insights_connection_string" {
  description = "Application Insights connection string"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = try(azurerm_log_analytics_workspace.main.id, null)
}

output "managed_identity_principal_id" {
  description = "Managed identity principal ID"
  value       = azurerm_user_assigned_identity.main.principal_id
}

output "managed_identity_client_id" {
  description = "Managed identity client ID (for agent configuration)"
  value       = azurerm_user_assigned_identity.main.client_id
}
