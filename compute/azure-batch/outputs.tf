output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "batch_account_id" {
  value = azurerm_batch_account.main.id
}

output "batch_account_endpoint" {
  value = azurerm_batch_account.main.account_endpoint
}

output "batch_principal_id" {
  value = azurerm_batch_account.main.identity[0].principal_id
}