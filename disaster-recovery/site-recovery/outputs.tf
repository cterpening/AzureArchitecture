output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "dr_resource_group_name" {
  value = azurerm_resource_group.dr.name
}
output "primary_vault_id" {
  value = azurerm_recovery_services_vault.primary.id
}
output "dr_vault_id" {
  value = azurerm_recovery_services_vault.dr.id
}
output "primary_vault_principal_id" {
  value = azurerm_recovery_services_vault.primary.identity[0].principal_id
}
