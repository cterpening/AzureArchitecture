output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "nat_gateway_id" {
  value = module.gateway_main.resource_id
}

output "nat_public_ip_address" {
  value = azurerm_public_ip.nat.ip_address
}

output "nat_public_ip_prefix" {
  value = azurerm_public_ip_prefix.nat.ip_prefix
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}

output "workload_subnet_id" {
  value = azurerm_subnet.workload.id
}

output "bastion_host_dns_name" {
  value = azurerm_bastion_host.main.dns_name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
