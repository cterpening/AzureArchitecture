output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "stream_analytics_job_name" {
  value = azurerm_stream_analytics_job.main.name
}

output "eventhub_namespace_name" {
  value = nonsensitive(module.namespace_main.resource.name)
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
