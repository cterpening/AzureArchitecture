output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "arc_cluster_id" {
  description = "Resource ID of the Arc-enabled Kubernetes cluster"
  value       = azurerm_arc_kubernetes_cluster.main.id
}

output "arc_cluster_name" {
  description = "Name of the Arc-enabled Kubernetes cluster"
  value       = azurerm_arc_kubernetes_cluster.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}