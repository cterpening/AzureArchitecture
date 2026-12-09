output "resource_group_primary" {
  value = azurerm_resource_group.primary.name
}

output "resource_group_dr" {
  value = azurerm_resource_group.dr.name
}

output "vault_primary_id" {
  value = module.vault_primary.resource_id
}

output "vault_dr_id" {
  value = module.vault_dr.resource_id
}

output "backup_policy_id" {
  value = azurerm_backup_policy_vm.daily.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
