output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "redis_cache_id" {
  value = module.redis_main.resource_id
}

output "redis_hostname" {
  value = nonsensitive(module.redis_main.resource.hostname)
}

output "redis_primary_connection_string" {
  value     = module.redis_main.resource.primary_connection_string
  sensitive = true
}

output "web_app_hostname" {
  value = azurerm_linux_web_app.main.default_hostname
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
