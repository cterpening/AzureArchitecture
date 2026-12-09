output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sql_server_fqdn" {
  value = nonsensitive(module.sql_main.resource.fully_qualified_domain_name)
}

output "database_name" {
  value = azurerm_mssql_database.main.name
}
