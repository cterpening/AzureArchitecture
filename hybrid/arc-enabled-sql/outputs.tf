output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "log_analytics_workspace_id" {
  value = one(azurerm_log_analytics_workspace.law[*].id)
}

output "key_vault_uri" {
  value = azurerm_key_vault.kv.vault_uri
}

output "assessment_storage_account" {
  value = azurerm_storage_account.assessment.name
}