output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "servicebus_namespace_name" {
  description = "Name of the Service Bus namespace"
  value       = nonsensitive(module.namespace_main.resource.name)
}

output "servicebus_namespace_endpoint" {
  description = "Endpoint of the Service Bus namespace"
  value       = nonsensitive(module.namespace_main.resource.endpoint)
}

output "orders_queue_name" {
  description = "Name of the orders queue"
  value       = azurerm_servicebus_queue.orders.name
}

output "events_topic_name" {
  description = "Name of the events topic"
  value       = azurerm_servicebus_topic.events.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}
