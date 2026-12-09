output "sql_server_id" { value = module.sql_main.resource_id }
output "sql_server_name" { value = module.sql_main.resource_name }
output "sql_server_fqdn" { value = nonsensitive(module.sql_main.resource.fully_qualified_domain_name) }
output "database_id" { value = azurerm_mssql_database.main.id }
output "database_name" { value = azurerm_mssql_database.main.name }
output "private_endpoint_id" { value = one(azurerm_private_endpoint.sql[*].id) }
output "private_dns_zone_id" { value = one(azurerm_private_dns_zone.sql[*].id) }
