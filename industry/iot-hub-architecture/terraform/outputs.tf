# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "iothub_name" {
  description = "Name of the IoT Hub"
  value       = azurerm_iothub.main.name
}

output "iothub_hostname" {
  description = "Hostname of the IoT Hub (for device connections)"
  value       = azurerm_iothub.main.hostname
}

output "iothub_event_hub_compatible_endpoint" {
  description = "Built-in Event Hub-compatible endpoint for direct consumers"
  value       = azurerm_iothub.main.event_hub_events_endpoint
}

output "iothub_event_hub_compatible_path" {
  description = "Built-in Event Hub-compatible path (event hub name)"
  value       = azurerm_iothub.main.event_hub_events_path
}

output "dps_name" {
  description = "Name of the Device Provisioning Service"
  value       = azurerm_iothub_dps.main.name
}

output "dps_id_scope" {
  description = "ID scope for DPS — required in device firmware for auto-provisioning"
  value       = azurerm_iothub_dps.main.id_scope
}

output "eventhub_namespace_name" {
  description = "Name of the Event Hubs namespace"
  value       = azurerm_eventhub_namespace.main.name
}

output "eventhub_telemetry_name" {
  description = "Name of the telemetry Event Hub"
  value       = azurerm_eventhub.telemetry.name
}

output "eventhub_alerts_name" {
  description = "Name of the alerts Event Hub"
  value       = azurerm_eventhub.alerts.name
}

output "storage_account_name" {
  description = "Name of the storage account (cold path telemetry archive)"
  value       = azurerm_storage_account.main.name
}

output "storage_telemetry_container" {
  description = "Name of the telemetry archive container"
  value       = azurerm_storage_container.telemetry.name
}

output "cosmosdb_account_name" {
  description = "Name of the Cosmos DB account (warm path device state)"
  value       = azurerm_cosmosdb_account.main.name
}

output "cosmosdb_endpoint" {
  description = "Endpoint URI for the Cosmos DB account"
  value       = azurerm_cosmosdb_account.main.endpoint
}

output "stream_analytics_job_name" {
  description = "Name of the Stream Analytics job"
  value       = azurerm_stream_analytics_job.main.name
}

output "function_app_name" {
  description = "Name of the Function App"
  value       = azurerm_linux_function_app.main.name
}

output "function_app_default_hostname" {
  description = "Default hostname of the Function App"
  value       = azurerm_linux_function_app.main.default_hostname
}

output "function_app_principal_id" {
  description = "Managed identity principal ID of the Function App"
  value       = azurerm_linux_function_app.main.identity[0].principal_id
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "application_insights_connection_string" {
  description = "Application Insights connection string"
  value       = one(azurerm_application_insights.main[*].connection_string)
  sensitive   = true
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key"
  value       = one(azurerm_application_insights.main[*].instrumentation_key)
  sensitive   = true
}
