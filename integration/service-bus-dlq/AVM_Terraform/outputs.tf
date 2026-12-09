output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "namespace_name" {
  value = nonsensitive(module.namespace_main.resource.name)
}

output "orders_queue_name" {
  value = azurerm_servicebus_queue.orders.name
}

output "dlq_processor_queue_name" {
  value = azurerm_servicebus_queue.dlq_processor.name
}
