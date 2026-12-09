output "resource_group_name" { value = azurerm_resource_group.main.name }
output "bot_name" { value = module.bot_main.name }
output "app_insights_instrumentation_key" {
  value     = azurerm_application_insights.main.instrumentation_key
  sensitive = true
}
output "workspace_id" { value = one(azurerm_log_analytics_workspace.main[*].id) }
