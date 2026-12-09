output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "static_web_app_name" {
  value = module.site_main.name
}

output "static_web_app_default_host_name" {
  value = module.site_main.resource_uri
}

output "static_web_app_api_key" {
  value     = module.site_main.api_key
  sensitive = true
}

output "storage_account_name" {
  value = azurerm_storage_account.assets.name
}

output "storage_static_website_url" {
  value = azurerm_storage_account.assets.primary_web_endpoint
}

output "cdn_endpoint_hostname" {
  value = azurerm_cdn_endpoint.assets.fqdn
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
