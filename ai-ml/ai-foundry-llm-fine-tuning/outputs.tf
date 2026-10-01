output "resource_group_name" { value = azurerm_resource_group.main.name }

output "ai_foundry_hub_id" { value = azurerm_machine_learning_workspace.hub.id }

output "openai_endpoint" { value = azurerm_cognitive_account.openai.endpoint }

output "storage_account_name" { value = azurerm_storage_account.main.name }