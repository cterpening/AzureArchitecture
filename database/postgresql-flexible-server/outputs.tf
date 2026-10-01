output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "postgresql_server_name" {
  value = azurerm_postgresql_flexible_server.main.name
}

output "postgresql_fqdn" {
  value = azurerm_postgresql_flexible_server.main.fqdn
}

output "postgresql_database_name" {
  value = azurerm_postgresql_flexible_server_database.app.name
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}