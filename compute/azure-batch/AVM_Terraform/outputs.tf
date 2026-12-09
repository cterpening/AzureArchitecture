output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "batch_account_id" {
  value = module.batch_main.resource_id
}

output "batch_account_endpoint" {
  value = nonsensitive(module.batch_main.resource.account_endpoint)
}

output "batch_principal_id" {
  value = nonsensitive(module.batch_main.resource.identity[0].principal_id)
}
