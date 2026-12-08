output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "container_group_id" {
  value = azurerm_container_group.main.id
}

output "container_group_ip" {
  value = azurerm_container_group.main.ip_address
}

output "container_group_fqdn" {
  value = azurerm_container_group.main.fqdn
}