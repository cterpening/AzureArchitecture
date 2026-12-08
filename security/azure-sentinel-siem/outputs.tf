output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sentinel_workspace_id" {
  value = one(azurerm_log_analytics_workspace.sentinel[*].id)
}

output "sentinel_workspace_name" {
  value = one(azurerm_log_analytics_workspace.sentinel[*].name)
}

output "automation_account_id" {
  value = azurerm_automation_account.main.id
}