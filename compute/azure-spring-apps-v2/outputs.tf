output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "spring_service_name" {
  value = azurerm_spring_cloud_service.spring.name
}

output "api_app_url" {
  value = azurerm_spring_cloud_app.api.url
}

output "key_vault_uri" {
  value = azurerm_key_vault.kv.vault_uri
}