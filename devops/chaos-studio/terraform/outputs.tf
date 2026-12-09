output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "vnet_id" {
  description = "Virtual network ID"
  value       = azurerm_virtual_network.this.id
}

output "chaos_experiment_deployment_id" {
  description = "Chaos experiment ARM deployment ID"
  value       = azurerm_resource_group_template_deployment.chaos_experiment.id
}
