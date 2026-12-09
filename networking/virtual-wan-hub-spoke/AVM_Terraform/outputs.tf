output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "virtual_wan_id" {
  value = module.wan.resource_id
}

output "virtual_hub_id" {
  value = module.wan.virtual_hub_resource_ids["primary"]
}

output "virtual_hub_name" {
  value = module.wan.virtual_hub_resource_names["primary"]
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