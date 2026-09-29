output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_service_name" {
  value = azurerm_linux_web_app.main.name
}

output "app_service_hostname" {
  value = azurerm_linux_web_app.main.default_hostname
}

output "autoscale_setting_id" {
  value = azurerm_monitor_autoscale_setting.main.id
}
