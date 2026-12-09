output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "apim_name" {
  description = "API Management service name."
  value       = azurerm_api_management.main.name
}

output "gateway_url" {
  description = "API Gateway URL."
  value       = azurerm_api_management.main.gateway_url
}

output "developer_portal_url" {
  description = "Developer portal URL."
  value       = azurerm_api_management.main.developer_portal_url
}

output "management_api_url" {
  description = "Management API URL."
  value       = azurerm_api_management.main.management_api_url
}

output "system_identity_principal_id" {
  description = "System-assigned managed identity principal ID."
  value       = azurerm_api_management.main.identity[0].principal_id
}
