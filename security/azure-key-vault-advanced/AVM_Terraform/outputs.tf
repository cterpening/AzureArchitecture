output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "key_vault_id" {
  value = module.vault.resource_id
}

output "key_vault_uri" {
  value = module.vault.uri
}
