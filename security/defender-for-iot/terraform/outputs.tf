output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "iothub_hostname" {
  value = azurerm_iothub.main.hostname
}

output "security_solution_id" {
  value = azurerm_iot_security_solution.main.id
}
