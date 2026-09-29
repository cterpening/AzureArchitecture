output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "private_link_service_id" {
  value = azurerm_private_link_service.main.id
}

output "private_link_service_alias" {
  value = azurerm_private_link_service.main.alias
}
