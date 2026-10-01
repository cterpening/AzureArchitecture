output "primary_aks_fqdn" {
  value = azurerm_kubernetes_cluster.primary.fqdn
}

output "secondary_aks_fqdn" {
  value = azurerm_kubernetes_cluster.secondary.fqdn
}

output "container_registry_login_server" {
  value = azurerm_container_registry.main.login_server
}

output "traffic_manager_fqdn" {
  value = azurerm_traffic_manager_profile.main.fqdn
}