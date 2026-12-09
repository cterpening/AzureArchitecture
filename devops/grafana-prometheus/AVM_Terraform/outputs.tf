output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "grafana_endpoint" {
  description = "Azure Managed Grafana endpoint URL."
  value       = (var.grafana_sku == "Standard" ? module.grafana[0].endpoint : azurerm_dashboard_grafana.legacy[0].endpoint)
}

output "grafana_id" {
  description = "Azure Managed Grafana resource ID."
  value       = (var.grafana_sku == "Standard" ? module.grafana[0].resource_id : azurerm_dashboard_grafana.legacy[0].id)
}

output "prometheus_query_endpoint" {
  description = "Azure Monitor workspace (Prometheus) query endpoint."
  value       = azurerm_monitor_workspace.prometheus.query_endpoint
}

output "prometheus_workspace_id" {
  description = "Azure Monitor workspace resource ID."
  value       = azurerm_monitor_workspace.prometheus.id
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID."
  value       = azurerm_log_analytics_workspace.main.id
}

output "grafana_system_identity_principal_id" {
  description = "Grafana system-assigned managed identity principal ID."
  value       = (var.grafana_sku == "Standard" ? module.grafana[0].system_assigned_mi_principal_id : azurerm_dashboard_grafana.legacy[0].identity[0].principal_id)
}
