output "log_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}