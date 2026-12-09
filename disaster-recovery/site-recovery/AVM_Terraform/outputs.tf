output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "dr_resource_group_name" {
  value = azurerm_resource_group.dr.name
}
output "primary_vault_id" {
  value = module.vault_primary.resource_id
}
output "dr_vault_id" {
  value = module.vault_dr.resource_id
}
output "primary_vault_principal_id" {
  value = module.vault_primary.resource.output.identity.principalId
}
