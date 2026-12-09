output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "openai_endpoint" {
  value = module.cognitive_openai.endpoint
}

output "openai_id" {
  value = module.cognitive_openai.resource_id
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}
