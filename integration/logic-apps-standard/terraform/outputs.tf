output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "logic_app_name" {
  description = "Logic App Standard name."
  value       = azurerm_logic_app_standard.main.name
}

output "logic_app_default_hostname" {
  description = "Logic App default hostname."
  value       = azurerm_logic_app_standard.main.default_hostname
}

output "logic_app_identity_principal_id" {
  description = "System-assigned managed identity principal ID."
  value       = azurerm_logic_app_standard.main.identity[0].principal_id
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

output "vnet_id" {
  description = "VNet resource ID."
  value       = azurerm_virtual_network.main.id
}
