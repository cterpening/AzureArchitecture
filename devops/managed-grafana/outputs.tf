output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "grafana_endpoint" {
  description = "Endpoint URL of the Azure Managed Grafana instance"
  value       = azurerm_dashboard_grafana.main.endpoint
}

output "grafana_id" {
  description = "Resource ID of the Azure Managed Grafana instance"
  value       = azurerm_dashboard_grafana.main.id
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}