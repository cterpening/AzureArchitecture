output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "apim_id" {
  value = azurerm_api_management.main.id
}

output "apim_gateway_url" {
  value = azurerm_api_management.main.gateway_url
}

output "apim_developer_portal_url" {
  value = azurerm_api_management.main.developer_portal_url
}

output "apim_principal_id" {
  value = azurerm_api_management.main.identity[0].principal_id
}