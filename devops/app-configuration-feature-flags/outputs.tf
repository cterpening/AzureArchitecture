output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_configuration_id" {
  value = azurerm_app_configuration.main.id
}

output "app_configuration_endpoint" {
  value = azurerm_app_configuration.main.endpoint
}

output "user_assigned_identity_id" {
  value = azurerm_user_assigned_identity.appconfig.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}