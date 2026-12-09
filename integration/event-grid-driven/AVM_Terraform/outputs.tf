output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "event_grid_topic_endpoint" {
  value = azurerm_eventgrid_topic.orders.endpoint
}

output "event_grid_domain_endpoint" {
  value = azurerm_eventgrid_domain.main.endpoint
}

output "service_bus_namespace_name" {
  value = nonsensitive(module.namespace_main.resource.name)
}

output "function_app_name" {
  value = azurerm_linux_function_app.dlq.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
