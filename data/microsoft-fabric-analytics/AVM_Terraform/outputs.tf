output "resource_group_name" {
  value       = azurerm_resource_group.main.name
  description = "Resource group name"
}

output "storage_account_name" {
  value       = azurerm_storage_account.main.name
  description = "ADLS Gen2 storage account (OneLake companion)"
}

output "log_analytics_workspace_id" {
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
  description = "Log Analytics workspace ID"
}

output "identity_client_id" {
  value       = azurerm_user_assigned_identity.main.client_id
  description = "Managed identity client ID"
}
