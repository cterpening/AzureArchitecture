output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "cluster_name" {
  value = azurerm_service_fabric_managed_cluster.main.name
}

output "cluster_id" {
  value = azurerm_service_fabric_managed_cluster.main.id
}
