output "sql_server_id" { value = azurerm_mssql_server.main.id }
output "sql_server_name" { value = azurerm_mssql_server.main.name }
output "sql_server_fqdn" { value = azurerm_mssql_server.main.fully_qualified_domain_name }
output "database_id" { value = azurerm_mssql_database.main.id }
output "database_name" { value = azurerm_mssql_database.main.name }
output "private_endpoint_id" { value = one(azurerm_private_endpoint.sql[*].id) }
output "private_dns_zone_id" { value = one(azurerm_private_dns_zone.sql[*].id) }
