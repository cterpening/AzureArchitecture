output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "apim_name" {
  description = "API Management service name."
  value       = module.apim_main.name
}

output "gateway_url" {
  description = "API Gateway URL."
  value       = module.apim_main.apim_gateway_url
}

output "developer_portal_url" {
  description = "Developer portal URL."
  value       = module.apim_main.developer_portal_url
}

output "management_api_url" {
  description = "Management API URL."
  value       = module.apim_main.apim_management_url
}

output "system_identity_principal_id" {
  description = "System-assigned managed identity principal ID."
  value       = nonsensitive(module.apim_main.resource.identity)[0].principal_id
}
