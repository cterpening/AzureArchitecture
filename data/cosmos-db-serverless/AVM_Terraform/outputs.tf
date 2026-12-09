output "resource_group_name" { value = azurerm_resource_group.main.name }
output "cosmos_account_name" { value = module.cosmos_main.name }
output "cosmos_endpoint" { value = module.cosmos_main.endpoint }
output "cosmos_primary_key" {
  value     = module.cosmos_main.cosmosdb_keys.primary_key
  sensitive = true
}
output "database_name" { value = azurerm_cosmosdb_sql_database.main.name }
output "container_name" { value = azurerm_cosmosdb_sql_container.items.name }
output "system_identity_principal_id" { value = module.cosmos_main.identity.principal_id }
