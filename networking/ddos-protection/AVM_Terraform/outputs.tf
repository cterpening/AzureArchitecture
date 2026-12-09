output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "ddos_protection_plan_id" {
  value = module.protection_main.resource_id
}

output "protected_vnet_id" {
  value = azurerm_virtual_network.protected.id
}

output "web_public_ip" {
  value = azurerm_public_ip.web.ip_address
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
