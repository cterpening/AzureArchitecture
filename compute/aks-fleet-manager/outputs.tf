output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "fleet_manager_id" {
  value = azurerm_kubernetes_fleet_manager.main.id
}

output "fleet_hub_fqdn" {
  value = azurerm_kubernetes_fleet_manager.main.hub_profile[0].fqdn
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}