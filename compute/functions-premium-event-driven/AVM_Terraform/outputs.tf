output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "function_app_name" {
  value = module.function_main.name
}

output "function_app_hostname" {
  value = nonsensitive(module.function_main.resource.output.properties.defaultHostName)
}

output "service_bus_namespace" {
  value = azurerm_servicebus_namespace.main.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
