output "resource_group_name" { value = azurerm_resource_group.main.name }
output "server_name" { value = azurerm_mariadb_server.main.name }
output "server_fqdn" { value = azurerm_mariadb_server.main.fqdn }
output "database_name" { value = azurerm_mariadb_database.main.name }
