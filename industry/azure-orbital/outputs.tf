output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "spacecraft_id" {
  value = azurerm_orbital_spacecraft.main.id
}
