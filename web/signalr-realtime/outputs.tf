output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "signalr_endpoint" {
  description = "Endpoint URL of the Azure SignalR Service"
  value       = "https://${azurerm_signalr_service.main.hostname}"
}

output "web_app_url" {
  description = "Default hostname URL of the Linux Web App"
  value       = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}