output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "citus_cluster_id" {
  value = azurerm_cosmosdb_postgresql_cluster.main.id
}

output "citus_coordinator_fqdn" {
  value = azurerm_cosmosdb_postgresql_cluster.main.servers[0].fqdn
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}