output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_service_url" {
  value = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "identity_client_id" {
  value = azurerm_user_assigned_identity.main.client_id
}