output "traffic_manager_fqdn" {
  value = module.traffic_main.fqdn
}

output "stamp_app_hostnames" {
  value = { for k, app in azurerm_linux_web_app.stamp : k => app.default_hostname }
}
