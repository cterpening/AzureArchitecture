output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "traffic_manager_fqdn" {
  description = "Traffic Manager profile FQDN."
  value       = azurerm_traffic_manager_profile.main.fqdn
}

output "primary_app_url" {
  description = "Primary App Service default hostname."
  value       = "https://${azurerm_linux_web_app.primary.default_hostname}"
}

output "secondary_app_url" {
  description = "Secondary App Service default hostname."
  value       = "https://${azurerm_linux_web_app.secondary.default_hostname}"
}

output "primary_app_identity" {
  description = "Primary app system-assigned managed identity principal ID."
  value       = azurerm_linux_web_app.primary.identity[0].principal_id
}
