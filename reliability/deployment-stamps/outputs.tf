output "traffic_manager_fqdn" {
  value = azurerm_traffic_manager_profile.main.fqdn
}

output "stamp_app_hostnames" {
  value = { for k, app in azurerm_linux_web_app.stamp : k => app.default_hostname }
}