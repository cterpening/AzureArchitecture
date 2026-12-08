output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "hpc_cache_id" {
  value = azurerm_hpc_cache.main.id
}

output "hpc_cache_mount_addresses" {
  value = azurerm_hpc_cache.main.mount_addresses
}