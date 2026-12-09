output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "hub_vnet_id" {
  value = azurerm_virtual_network.hub.id
}

output "expressroute_gateway_id" {
  value = module.gateway_expressroute.virtual_network_gateway.id
}

output "expressroute_gateway_name" {
  value = module.gateway_expressroute.virtual_network_gateway.name
}

output "vpn_gateway_id" {
  value = module.gateway_vpn.virtual_network_gateway.id
}

output "vpn_gateway_name" {
  value = module.gateway_vpn.virtual_network_gateway.name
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
