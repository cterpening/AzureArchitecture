output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aks_name" {
  value = azurerm_kubernetes_cluster.main.name
}

output "agw_id" {
  value = azurerm_application_gateway.main.id
}

output "agw_public_ip" {
  value = azurerm_public_ip.agw.ip_address
}
