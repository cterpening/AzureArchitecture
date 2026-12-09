output "afd_endpoint_hostname" {
  value = azurerm_cdn_frontdoor_endpoint.main.host_name
}

output "origin_host_name" {
  value = local.origin_host_name
}

output "storage_account_name" {
  value = one(azurerm_storage_account.origin[*].name)
}

output "static_web_app_hostname" {
  value = one(azurerm_static_web_app.site[*].default_host_name)
}
