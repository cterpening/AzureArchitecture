output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "purview_account_id" {
  value = azurerm_purview_account.main.id
}

output "purview_principal_id" {
  value = azurerm_purview_account.main.identity[0].principal_id
}