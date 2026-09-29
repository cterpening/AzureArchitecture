output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "resource_graph_query_deployment_id" {
  description = "Resource Graph shared query ARM deployment ID"
  value       = azurerm_resource_group_template_deployment.resource_graph_query.id
}
