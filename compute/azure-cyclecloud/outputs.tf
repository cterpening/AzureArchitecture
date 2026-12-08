output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "storage_account_id" {
  value = azurerm_storage_account.main.id
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}