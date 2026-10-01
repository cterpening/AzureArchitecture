output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "key_vault_id" {
  value = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "app_identity_client_id" {
  value = azurerm_user_assigned_identity.app.client_id
}

output "managed_hsm_uri" {
  value = var.deploy_managed_hsm ? azurerm_key_vault_managed_hardware_security_module.main[0].hsm_uri : null
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}