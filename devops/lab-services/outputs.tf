output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.this.name
}

output "lab_plan_id" {
  description = "Lab Plan resource ID"
  value       = azurerm_lab_service_plan.this.id
}

output "lab_id" {
  description = "Lab resource ID"
  value       = azurerm_lab_service_lab.this.id
}
