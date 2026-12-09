output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "apim_id" {
  value = module.apim_main.resource_id
}

output "apim_gateway_url" {
  value = module.apim_main.apim_gateway_url
}

output "apim_developer_portal_url" {
  value = module.apim_main.developer_portal_url
}

output "apim_principal_id" {
  value = nonsensitive(module.apim_main.resource.identity)[0].principal_id
}
