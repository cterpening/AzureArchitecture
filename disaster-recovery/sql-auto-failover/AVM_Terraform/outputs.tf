output "failover_group_id" {
  value = azurerm_mssql_failover_group.main.id
}

output "primary_server_fqdn" {
  value = nonsensitive(module.sql_primary.resource.fully_qualified_domain_name)
}

output "secondary_server_fqdn" {
  value = nonsensitive(module.sql_secondary.resource.fully_qualified_domain_name)
}
