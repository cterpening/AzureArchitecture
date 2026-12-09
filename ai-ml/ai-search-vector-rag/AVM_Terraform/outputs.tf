output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "search_service_name" {
  value = nonsensitive(module.search_main.resource.name)
}

output "search_service_endpoint" {
  value = "https://${nonsensitive(module.search_main.resource.name)}.search.windows.net"
}

output "openai_endpoint" {
  value = module.cognitive_openai.endpoint
}

output "storage_account_name" {
  value = azurerm_storage_account.corpus.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
