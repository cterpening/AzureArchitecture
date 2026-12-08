output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "recovery_vault_id" {
  value = azurerm_recovery_services_vault.main.id
}

output "recovery_vault_name" {
  value = azurerm_recovery_services_vault.main.name
}

output "backup_policy_id" {
  value = azurerm_backup_policy_vm.main.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}