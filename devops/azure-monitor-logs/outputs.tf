output "workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "workspace_customer_id" {
  value = one(azurerm_log_analytics_workspace.main[*].workspace_id)
}