output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "virtual_wan_id" {
  value = azurerm_virtual_wan.main.id
}

output "virtual_hub_id" {
  value = azurerm_virtual_hub.primary.id
}

output "virtual_hub_name" {
  value = azurerm_virtual_hub.primary.name
}

output "spoke_a_vnet_id" {
  value = azurerm_virtual_network.workload_a.id
}

output "spoke_b_vnet_id" {
  value = azurerm_virtual_network.workload_b.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}