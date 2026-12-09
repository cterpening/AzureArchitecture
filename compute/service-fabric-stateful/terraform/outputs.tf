output "resource_group_name" {
  value = azurerm_service_fabric_cluster.main.resource_group_name
}

output "cluster_name" {
  value = azurerm_service_fabric_cluster.main.name
}

output "cluster_endpoint" {
  value = azurerm_service_fabric_cluster.main.management_endpoint
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}