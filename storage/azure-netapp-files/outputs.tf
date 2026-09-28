output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "netapp_account_name" {
  description = "Azure NetApp Files account name."
  value       = azurerm_netapp_account.main.name
}

output "capacity_pool_name" {
  description = "Capacity pool name."
  value       = azurerm_netapp_pool.main.name
}

output "volume_name" {
  description = "NetApp volume name."
  value       = azurerm_netapp_volume.main.name
}

output "volume_mount_ip" {
  description = "Mount target IP address for NFS clients."
  value       = azurerm_netapp_volume.main.mount_ip_addresses
}

output "vnet_id" {
  description = "VNet resource ID."
  value       = azurerm_virtual_network.main.id
}

output "netapp_subnet_id" {
  description = "Delegated subnet ID."
  value       = azurerm_subnet.netapp.id
}
