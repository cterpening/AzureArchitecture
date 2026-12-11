output "primary_resource_group" {
  value = azurerm_resource_group.secondary.name
}

output "secondary_resource_group" {
  value = azurerm_resource_group.secondary.name
}

output "recovery_vault_id" {
  value = module.vault_asr.resource_id
}

output "replication_policy_id" {
  value = azurerm_site_recovery_replication_policy.policy.id
}
