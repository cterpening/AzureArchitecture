output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the resource group"
  value       = azurerm_resource_group.main.id
}

output "recovery_services_vault_id" {
  description = "Resource ID of the Recovery Services Vault"
  value       = azurerm_recovery_services_vault.main.id
}

output "recovery_services_vault_name" {
  description = "Name of the Recovery Services Vault"
  value       = azurerm_recovery_services_vault.main.name
}

output "backup_policy_id" {
  description = "Resource ID of the VM backup policy"
  value       = azurerm_backup_policy_vm.daily.id
}

output "backup_policy_name" {
  description = "Name of the VM backup policy"
  value       = azurerm_backup_policy_vm.daily.name
}

output "user_assigned_identity_id" {
  description = "Resource ID of the user-assigned managed identity"
  value       = azurerm_user_assigned_identity.backup.id
}

output "user_assigned_identity_principal_id" {
  description = "Principal ID (object ID) of the user-assigned managed identity"
  value       = azurerm_user_assigned_identity.backup.principal_id
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

output "protected_vm_ids" {
  description = "Map of source VM resource IDs to their azurerm_backup_protected_vm resource IDs"
  value       = { for k, v in azurerm_backup_protected_vm.vms : k => v.id }
}
