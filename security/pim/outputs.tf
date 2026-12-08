output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "audit_storage_name" {
  value = azurerm_storage_account.audit.name
}

output "breakglass_identity_client_id" {
  value = one(azurerm_user_assigned_identity.breakglass[*].client_id)
}