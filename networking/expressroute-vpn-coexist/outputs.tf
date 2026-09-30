output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

output "vnet_id" {
  description = "ID of the virtual network"
  value       = azurerm_virtual_network.main.id
}

output "gateway_subnet_id" {
  description = "ID of the GatewaySubnet"
  value       = azurerm_subnet.gateway.id
}

output "vpn_gateway_id" {
  description = "ID of the VPN Gateway"
  value       = azurerm_virtual_network_gateway.vpn.id
}

output "vpn_gateway_public_ip" {
  description = "Public IP address of the VPN Gateway"
  value       = azurerm_public_ip.vpn_gateway.ip_address
}

output "er_gateway_id" {
  description = "ID of the ExpressRoute Gateway if enabled, otherwise null"
  value       = var.enable_expressroute ? azurerm_virtual_network_gateway.expressroute[0].id : null
}

output "er_gateway_public_ip" {
  description = "Public IP of the ExpressRoute Gateway if enabled, otherwise null"
  value       = var.enable_expressroute ? azurerm_public_ip.er_gateway[0].ip_address : null
}

output "local_network_gateway_id" {
  description = "ID of the on-premises local network gateway"
  value       = azurerm_local_network_gateway.onprem.id
}

output "vpn_connection_id" {
  description = "ID of the VPN gateway connection"
  value       = azurerm_virtual_network_gateway_connection.vpn.id
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

output "managed_identity_principal_id" {
  description = "Principal ID of the user-assigned managed identity"
  value       = azurerm_user_assigned_identity.main.principal_id
}

output "portal_resource_group_url" {
  description = "Azure Portal URL for the resource group"
  value       = "https://portal.azure.com/#@/resource${azurerm_resource_group.main.id}"
}
