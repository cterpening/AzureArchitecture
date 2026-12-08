output "failover_group_id" {
  value = azurerm_mssql_failover_group.main.id
}

output "primary_server_fqdn" {
  value = azurerm_mssql_server.primary.fully_qualified_domain_name
}

output "secondary_server_fqdn" {
  value = azurerm_mssql_server.secondary.fully_qualified_domain_name
}