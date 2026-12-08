output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "container_app_environment_id" {
  value = azurerm_container_app_environment.main.id
}

output "scheduled_job_name" {
  value = azurerm_container_app_job.scheduled.name
}

output "event_driven_job_name" {
  value = azurerm_container_app_job.event_driven.name
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "trigger_queue_name" {
  value = azurerm_storage_queue.trigger.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}