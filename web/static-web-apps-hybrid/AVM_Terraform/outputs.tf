output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "swa_name" {
  value = module.site_main.name
}

output "swa_default_hostname" {
  value = module.site_main.resource_uri
}

output "swa_api_key" {
  value     = module.site_main.api_key
  sensitive = true
}
