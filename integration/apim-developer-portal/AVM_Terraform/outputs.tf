output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "apim_gateway_url" {
  description = "APIM gateway URL"
  value       = module.apim_main.apim_gateway_url
}

output "apim_portal_url" {
  description = "APIM developer portal URL"
  value       = module.apim_main.developer_portal_url
}

output "apim_management_api_url" {
  description = "APIM management API URL"
  value       = module.apim_main.apim_management_url
}

output "apim_name" {
  description = "API Management name"
  value       = module.apim_main.name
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
