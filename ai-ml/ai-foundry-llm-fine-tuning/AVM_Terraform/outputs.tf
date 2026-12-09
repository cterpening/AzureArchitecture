output "resource_group_name" { value = azurerm_resource_group.main.name }

output "ai_foundry_hub_id" { value = module.ml_hub.resource_id }

output "openai_endpoint" { value = module.cognitive_openai.endpoint }

output "storage_account_name" { value = azurerm_storage_account.main.name }
