output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_service_name" {
  value = module.site_main.name
}

output "app_service_hostname" {
  value = module.site_main.resource_uri
}

output "autoscale_setting_id" {
  value = azurerm_monitor_autoscale_setting.main.id
}
