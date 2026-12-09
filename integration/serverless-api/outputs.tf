output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "function_app_name" {
  description = "Name of the Function App"
  value       = azurerm_function_app_flex_consumption.main.name
}

output "function_app_url" {
  description = "Default URL of the Function App"
  value       = "https://${azurerm_function_app_flex_consumption.main.default_hostname}"
}

output "function_app_principal_id" {
  description = "Principal ID of the Function App managed identity"
  value       = azurerm_function_app_flex_consumption.main.identity[0].principal_id
}

output "api_management_name" {
  description = "Name of the API Management instance"
  value       = azurerm_api_management.main.name
}

output "api_management_gateway_url" {
  description = "Gateway URL of the API Management instance"
  value       = azurerm_api_management.main.gateway_url
}

output "api_management_portal_url" {
  description = "Developer portal URL of the API Management instance"
  value       = azurerm_api_management.main.developer_portal_url
}

output "api_management_management_url" {
  description = "Management API URL of the API Management instance"
  value       = azurerm_api_management.main.management_api_url
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "storage_account_name" {
  description = "Name of the Storage Account"
  value       = azurerm_storage_account.main.name
}

output "application_insights_name" {
  description = "Name of the Application Insights instance"
  value       = one(azurerm_application_insights.main[*].name)
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

output "cosmos_db_endpoint" {
  description = "Endpoint URL of the Cosmos DB account"
  value       = var.enable_cosmos_db ? azurerm_cosmosdb_account.main[0].endpoint : null
}

output "cosmos_db_primary_key" {
  description = "Primary key for Cosmos DB account"
  value       = var.enable_cosmos_db ? azurerm_cosmosdb_account.main[0].primary_key : null
  sensitive   = true
}

output "api_base_url" {
  description = "Base URL for API calls through API Management"
  value       = var.configure_api_backend ? "${azurerm_api_management.main.gateway_url}/api" : null
}