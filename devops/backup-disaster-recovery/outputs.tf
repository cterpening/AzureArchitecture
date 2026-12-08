output "resource_group_primary" {
  value = azurerm_resource_group.primary.name
}

output "resource_group_dr" {
  value = azurerm_resource_group.dr.name
}

output "vault_primary_id" {
  value = azurerm_recovery_services_vault.primary.id
}

output "vault_dr_id" {
  value = azurerm_recovery_services_vault.dr.id
}

output "backup_policy_id" {
  value = azurerm_backup_policy_vm.daily.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}