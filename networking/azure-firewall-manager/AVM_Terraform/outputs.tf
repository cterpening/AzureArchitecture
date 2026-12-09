output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "firewall_policy_id" {
  value = module.policy_main.resource_id
}

output "log_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
