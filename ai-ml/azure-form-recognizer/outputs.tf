output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "cognitive_account_id" {
  value = azurerm_cognitive_account.main.id
}

output "cognitive_account_endpoint" {
  value = azurerm_cognitive_account.main.endpoint
}

output "principal_id" {
  value = azurerm_cognitive_account.main.identity[0].principal_id
}