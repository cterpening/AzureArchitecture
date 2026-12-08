output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "dns_resolver_id" {
  value = azurerm_private_dns_resolver.main.id
}

output "dns_inbound_endpoint_ip" {
  value = azurerm_private_dns_resolver_inbound_endpoint.main.ip_configurations[0].private_ip_address
}