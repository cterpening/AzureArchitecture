output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "logic_app_standard_id" {
  value = azurerm_logic_app_standard.main.id
}

output "logic_app_standard_name" {
  value = azurerm_logic_app_standard.main.name
}

output "integration_account_id" {
  value = azurerm_logic_app_integration_account.main.id
}

output "service_bus_namespace_name" {
  value = azurerm_servicebus_namespace.main.name
}

output "service_bus_primary_connection_string" {
  value     = azurerm_servicebus_namespace.main.default_primary_connection_string
  sensitive = true
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}