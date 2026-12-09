output "landing_zone_mg_id" {
  value = azurerm_management_group.landing_zone.id
}

output "platform_mg_id" {
  value = azurerm_management_group.platform.id
}

output "workloads_mg_id" {
  value = azurerm_management_group.workloads.id
}

output "hub_vnet_id" {
  value = azurerm_virtual_network.hub.id
}

output "firewall_private_ip" {
  value = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
