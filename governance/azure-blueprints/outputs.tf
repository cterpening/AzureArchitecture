output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "blueprint_deployment_id" {
  description = "Blueprint metadata deployment ID"
  value       = azurerm_resource_group_template_deployment.blueprint_meta.id
}
