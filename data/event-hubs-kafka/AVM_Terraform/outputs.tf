output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "eventhub_namespace_name" {
  value = nonsensitive(module.namespace_main.resource.name)
}

output "eventhub_namespace_fqdn" {
  value = "${nonsensitive(module.namespace_main.resource.name)}.servicebus.windows.net"
}

output "kafka_bootstrap_server" {
  value       = "${nonsensitive(module.namespace_main.resource.name)}.servicebus.windows.net:9093"
  description = "Kafka-compatible bootstrap server endpoint (SASL_SSL)"
}

output "telemetry_hub_name" {
  value = azurerm_eventhub.telemetry.name
}

output "orders_hub_name" {
  value = azurerm_eventhub.orders.name
}

output "capture_storage_account" {
  value = azurerm_storage_account.capture.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
