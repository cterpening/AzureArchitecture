output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

output "virtual_wan_id" {
  description = "ID of the Virtual WAN"
  value       = azurerm_virtual_wan.main.id
}

output "virtual_hub_id" {
  description = "ID of the Virtual Hub"
  value       = azurerm_virtual_hub.main.id
}

output "virtual_hub_default_route_table_id" {
  description = "ID of the Virtual Hub default route table"
  value       = azurerm_virtual_hub.main.default_route_table_id
}

output "vpn_gateway_id" {
  description = "ID of the VPN Gateway attached to the hub"
  value       = azurerm_vpn_gateway.main.id
}

output "expressroute_gateway_id" {
  description = "ID of the ExpressRoute Gateway if enabled, otherwise null"
  value       = var.enable_expressroute_gateway ? azurerm_express_route_gateway.main[0].id : null
}

output "spoke1_vnet_id" {
  description = "ID of spoke 1 virtual network"
  value       = azurerm_virtual_network.spoke1.id
}

output "spoke2_vnet_id" {
  description = "ID of spoke 2 virtual network"
  value       = azurerm_virtual_network.spoke2.id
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
