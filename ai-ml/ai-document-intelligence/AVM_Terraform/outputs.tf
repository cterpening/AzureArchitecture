output "resource_group_name" { value = azurerm_resource_group.main.name }

output "document_intelligence_id" { value = module.cognitive_docintel.resource_id }

output "document_intelligence_endpoint" { value = module.cognitive_docintel.endpoint }

output "storage_account_name" { value = azurerm_storage_account.main.name }

output "managed_identity_client_id" { value = azurerm_user_assigned_identity.main.client_id }
