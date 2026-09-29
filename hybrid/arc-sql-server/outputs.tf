output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "log_workspace_id" {
  value = azurerm_log_analytics_workspace.this.id
}
