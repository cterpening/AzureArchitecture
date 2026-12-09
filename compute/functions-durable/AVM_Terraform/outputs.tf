output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "function_app_name" {
  description = "Azure Function App name."
  value       = module.function_main.name
}

output "function_app_default_hostname" {
  description = "Function App default hostname."
  value       = nonsensitive(module.function_main.resource.output.properties.defaultHostName)
}

output "function_app_id" {
  description = "Function App resource ID."
  value       = module.function_main.resource_id
}

output "app_insights_instrumentation_key" {
  description = "App Insights instrumentation key (sensitive)."
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

output "app_insights_connection_string" {
  description = "App Insights connection string (sensitive)."
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

output "storage_account_name" {
  description = "Storage account name."
  value       = azurerm_storage_account.main.name
}

output "system_identity_principal_id" {
  description = "Function App system-assigned identity principal ID."
  value       = module.function_main.system_assigned_mi_principal_id
}
