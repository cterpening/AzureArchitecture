output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "static_website_url" {
  value = azurerm_storage_account.static.primary_web_endpoint
}

output "cdn_endpoint_hostname" {
  value = azurerm_cdn_endpoint.endpoint.fqdn
}

output "storage_account_name" {
  value = azurerm_storage_account.static.name
}
