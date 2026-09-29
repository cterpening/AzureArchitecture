output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

output "workbook_id" {
  value = azurerm_application_insights_workbook.main.id
}
