output "resource_group_name" { value = azurerm_resource_group.main.name }
output "cosmos_account_name" { value = azurerm_cosmosdb_account.main.name }
output "cosmos_endpoint" { value = azurerm_cosmosdb_account.main.endpoint }
output "cosmos_primary_key" {
  value     = azurerm_cosmosdb_account.main.primary_key
  sensitive = true
}
output "database_name" { value = azurerm_cosmosdb_sql_database.main.name }
output "container_name" { value = azurerm_cosmosdb_sql_container.items.name }
output "system_identity_principal_id" { value = azurerm_cosmosdb_account.main.identity[0].principal_id }
