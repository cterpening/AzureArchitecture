output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "lighthouse_definition_id" {
  value = azurerm_lighthouse_definition.msp_access.id
}

output "lighthouse_assignment_id" {
  value = azurerm_lighthouse_assignment.msp_access.id
}
