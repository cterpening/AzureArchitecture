output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "hub_vnet_id" {
  value = azurerm_virtual_network.hub.id
}

output "expressroute_gateway_id" {
  value = azurerm_virtual_network_gateway.expressroute.id
}

output "expressroute_gateway_name" {
  value = azurerm_virtual_network_gateway.expressroute.name
}

output "vpn_gateway_id" {
  value = azurerm_virtual_network_gateway.vpn.id
}

output "vpn_gateway_name" {
  value = azurerm_virtual_network_gateway.vpn.name
}

output "vpn_gateway_public_ip_1" {
  value = azurerm_public_ip.vpn_gateway.ip_address
}

output "vpn_gateway_public_ip_2" {
  value = azurerm_public_ip.vpn_gateway_aa.ip_address
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}