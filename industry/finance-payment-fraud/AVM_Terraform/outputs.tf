output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "stream_analytics_job_name" {
  description = "Name of the Stream Analytics job."
  value       = azurerm_stream_analytics_job.main.name
}

output "eventhub_namespace_name" {
  description = "Name of the Event Hubs namespace."
  value       = nonsensitive(module.eventhub_main.resource.name)
}

output "storage_account_name" {
  description = "Name of the storage account."
  value       = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}
