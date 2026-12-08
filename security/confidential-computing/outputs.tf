output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "confidential_vm_id" {
  value = azurerm_linux_virtual_machine.confidential.id
}

output "key_vault_id" {
  value = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "managed_identity_principal_id" {
  value = azurerm_user_assigned_identity.cc_vm.principal_id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}