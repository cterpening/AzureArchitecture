output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}

output "vpn_gateway_id" {
  value = azurerm_virtual_network_gateway.vpn.id
}

output "vpn_gateway_public_ip" {
  value = azurerm_public_ip.vpn_gw.ip_address
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}