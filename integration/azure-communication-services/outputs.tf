output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "communication_service_id" {
  value = azurerm_communication_service.main.id
}

output "communication_service_name" {
  value = azurerm_communication_service.main.name
}