output "resource_group_primary" {
  value = azurerm_resource_group.primary.name
}

output "aks_primary_fqdn" {
  value = azurerm_kubernetes_cluster.primary.fqdn
}

output "front_door_endpoint" {
  value = azurerm_cdn_frontdoor_profile.main.id
}