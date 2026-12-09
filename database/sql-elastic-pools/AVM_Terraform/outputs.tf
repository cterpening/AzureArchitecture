output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sql_server_fqdn" {
  value = nonsensitive(module.sql_main.resource.fully_qualified_domain_name)
}

output "elastic_pool_id" {
  value = azurerm_mssql_elasticpool.main.id
}

output "database_tenant_a_id" {
  value = azurerm_mssql_database.tenant_a.id
}

output "database_tenant_b_id" {
  value = azurerm_mssql_database.tenant_b.id
}

output "database_tenant_c_id" {
  value = azurerm_mssql_database.tenant_c.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
