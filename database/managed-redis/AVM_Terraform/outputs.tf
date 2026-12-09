output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "redis_hostname" {
  description = "Hostname of the Redis cache."
  value       = nonsensitive(module.redis_main.resource.hostname)
}

output "redis_ssl_port" {
  description = "SSL port for the Redis cache."
  value       = nonsensitive(module.redis_main.resource.ssl_port)
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}
