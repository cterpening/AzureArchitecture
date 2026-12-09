output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aks_name" {
  value = azurerm_kubernetes_cluster.main.name
}

output "agw_id" {
  value = module.gateway_main.resource_id
}

output "agw_public_ip" {
  value = azurerm_public_ip.agw.ip_address
}
