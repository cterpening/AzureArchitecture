output "resource_group_name" { value = azurerm_resource_group.main.name }
output "maps_account_name" { value = azurerm_maps_account.main.name }
output "maps_account_id" { value = azurerm_maps_account.main.id }
output "system_identity_principal_id" { value = azurerm_maps_account.main.identity[0].principal_id }
output "primary_access_key" {
  value     = azurerm_maps_account.main.primary_access_key
  sensitive = true
}
