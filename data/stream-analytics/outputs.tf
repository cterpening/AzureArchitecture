output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "stream_analytics_job_id" {
  value = azurerm_stream_analytics_job.main.id
}