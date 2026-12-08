output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "app_insights_connection_string" {
  description = "Application Insights connection string"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

output "action_group_id" {
  description = "Resource ID of the monitor action group"
  value       = one(azurerm_monitor_action_group.main[*].id)
}