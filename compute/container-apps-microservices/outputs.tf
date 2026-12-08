output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "container_app_environment_id" {
  description = "Container Apps Environment ID"
  value       = azurerm_container_app_environment.main.id
}

output "container_app_urls" {
  description = "Map of app name to FQDN"
  value       = { for k, v in azurerm_container_app.apps : k => v.ingress[0].fqdn }
}

output "acr_login_server" {
  description = "Container Registry login server"
  value       = azurerm_container_registry.main.login_server
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = azurerm_key_vault.main.vault_uri
}

output "identity_client_id" {
  description = "Managed identity client ID"
  value       = azurerm_user_assigned_identity.main.client_id
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = one(azurerm_log_analytics_workspace.main[*].id)
}

output "service_bus_endpoint" {
  description = "Service Bus namespace endpoint (if deployed)"
  value       = var.enable_service_bus ? azurerm_servicebus_namespace.main[0].endpoint : null
}
