output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "eventhub_namespace_name" {
  description = "Name of the Event Hubs namespace."
  value       = nonsensitive(module.namespace_main.resource.name)
}

output "schema_group_avro_name" {
  description = "Name of the Avro schema group."
  value       = azurerm_eventhub_namespace_schema_group.avro.name
}

output "schema_group_json_name" {
  description = "Name of the JSON schema group."
  value       = azurerm_eventhub_namespace_schema_group.json.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}
