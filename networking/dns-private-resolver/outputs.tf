output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "dns_resolver_id" {
  value = azurerm_private_dns_resolver.main.id
}

output "inbound_endpoint_ip" {
  value = azurerm_private_dns_resolver_inbound_endpoint.main.ip_configurations[0].private_ip_address
}

output "dns_forwarding_ruleset_id" {
  value = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}