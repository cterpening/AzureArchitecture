output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

output "application_gateway_id" {
  description = "ID of the Application Gateway"
  value       = azurerm_application_gateway.main.id
}

output "application_gateway_public_ip" {
  description = "Public IP address of the Application Gateway"
  value       = azurerm_public_ip.app_gateway.ip_address
}

output "application_gateway_fqdn" {
  description = "FQDN of the Application Gateway"
  value       = azurerm_public_ip.app_gateway.fqdn
}

output "api_management_id" {
  description = "ID of the API Management instance"
  value       = azurerm_api_management.main.id
}

output "api_management_gateway_url" {
  description = "Gateway URL of the API Management instance"
  value       = azurerm_api_management.main.gateway_url
}

output "api_management_developer_portal_url" {
  description = "Developer portal URL of the API Management instance"
  value       = azurerm_api_management.main.developer_portal_url
}

output "api_management_management_api_url" {
  description = "Management API URL of the API Management instance"
  value       = azurerm_api_management.main.management_api_url
}

output "virtual_network_id" {
  description = "ID of the virtual network"
  value       = azurerm_virtual_network.main.id
}

output "app_gateway_subnet_id" {
  description = "ID of the Application Gateway subnet"
  value       = azurerm_subnet.app_gateway.id
}

output "apim_subnet_id" {
  description = "ID of the API Management subnet"
  value       = azurerm_subnet.apim.id
}

output "backend_subnet_id" {
  description = "ID of the backend services subnet"
  value       = azurerm_subnet.backend.id
}

output "key_vault_id" {
  description = "ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = one(azurerm_log_analytics_workspace.main[*].name)
}

output "application_insights_id" {
  description = "ID of the Application Insights instance"
  value       = try(azurerm_application_insights.main[0].id, null)
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key of the Application Insights instance"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string of the Application Insights instance"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

output "apim_managed_identity_principal_id" {
  description = "Principal ID of the APIM managed identity"
  value       = azurerm_user_assigned_identity.apim.principal_id
}
