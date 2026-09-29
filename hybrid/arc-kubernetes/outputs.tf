output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "arc_cluster_deployment_id" {
  description = "Arc cluster ARM deployment ID"
  value       = azurerm_resource_group_template_deployment.arc_cluster.id
}

output "log_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = azurerm_log_analytics_workspace.this.id
}
