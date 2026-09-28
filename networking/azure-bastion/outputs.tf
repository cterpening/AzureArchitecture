output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "bastion_name" {
  description = "Azure Bastion host name."
  value       = azurerm_bastion_host.main.name
}

output "bastion_fqdn" {
  description = "Bastion FQDN (internal)."
  value       = azurerm_bastion_host.main.dns_name
}

output "bastion_public_ip" {
  description = "Bastion public IP address."
  value       = azurerm_public_ip.bastion.ip_address
}

output "vnet_id" {
  description = "VNet resource ID."
  value       = azurerm_virtual_network.main.id
}

output "vm_subnet_id" {
  description = "VM workload subnet ID."
  value       = azurerm_subnet.vm.id
}
