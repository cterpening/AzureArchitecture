output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "virtual_wan_id" {
  value = module.wan.resource_id
}

output "virtual_hub_id" {
  value = module.wan.virtual_hub_resource_ids["primary"]
}

output "vpn_gateway_id" {
  value = azurerm_vpn_gateway.main.id
}

output "spoke1_vnet_id" {
  value = azurerm_virtual_network.spoke1.id
}

output "spoke2_vnet_id" {
  value = azurerm_virtual_network.spoke2.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}