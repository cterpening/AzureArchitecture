output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "data_factory_id" {
  value = azurerm_data_factory.main.id
}

output "data_factory_name" {
  value = azurerm_data_factory.main.name
}

output "raw_storage_account_name" {
  value = azurerm_storage_account.raw.name
}

output "curated_storage_account_name" {
  value = azurerm_storage_account.curated.name
}

output "sql_server_fqdn" {
  value = azurerm_mssql_server.main.fully_qualified_domain_name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}