output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "dev_center_id" {
  description = "Dev Center resource ID"
  value       = module.devcenter_this.resource_id
}

output "dev_center_name" {
  description = "Dev Center name"
  value       = module.devcenter_this.resource.name
}

output "dev_center_project_id" {
  description = "Dev Center Project resource ID"
  value       = azurerm_dev_center_project.this.id
}

output "dev_center_principal_id" {
  description = "Dev Center system-assigned managed identity principal ID"
  value       = module.devcenter_this.resource.identity[0].principal_id
}
