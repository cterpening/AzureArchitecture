output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "app_service_url" {
  description = "Default HTTPS URL of the web app"
  value       = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "health_check_url" {
  description = "Full URL of the health endpoint"
  value       = "https://${azurerm_linux_web_app.main.default_hostname}${var.health_path}"
}

output "app_service_principal_id" {
  description = "SystemAssigned managed identity principal ID"
  value       = azurerm_linux_web_app.main.identity[0].principal_id
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}

output "web_test_id" {
  description = "Application Insights standard web test resource ID"
  value       = one(azurerm_application_insights_standard_web_test.health[*].id)
}
