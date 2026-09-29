output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "iothub_hostname" {
  value = azurerm_iothub.main.hostname
}

output "dps_id" {
  value = azurerm_iothub_dps.main.id
}
