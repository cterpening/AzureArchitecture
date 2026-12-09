output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "log_analytics_workspace_id" {
  value = one(azurerm_log_analytics_workspace.law[*].id)
}

output "security_center_workspace_id" {
  value = one(azurerm_security_center_workspace.sc_workspace[*].id)
}