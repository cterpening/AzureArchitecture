output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "cognitive_account_id" {
  value = module.cognitive_main.resource_id
}

output "cognitive_account_endpoint" {
  value = module.cognitive_main.endpoint
}

output "principal_id" {
  value = module.cognitive_main.system_assigned_mi_principal_id
}
