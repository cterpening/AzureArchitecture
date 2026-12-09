output "resource_group_name" { value = azurerm_resource_group.main.name }
output "account_name" { value = azurerm_cognitive_account.main.name }
output "endpoint" { value = azurerm_cognitive_account.main.endpoint }
output "system_identity_principal_id" { value = azurerm_cognitive_account.main.identity[0].principal_id }
output "primary_access_key" {
  value     = azurerm_cognitive_account.main.primary_access_key
  sensitive = true
}
