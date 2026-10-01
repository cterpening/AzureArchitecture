output "resource_group_name" {
  description = "Resource group name"
  value       = azurerm_resource_group.main.name
}

output "hub_vnet_id" {
  description = "Hub VNet resource ID"
  value       = azurerm_virtual_network.hub.id
}

output "hub_vnet_name" {
  description = "Hub VNet name"
  value       = azurerm_virtual_network.hub.name
}

output "private_endpoint_subnet_id" {
  description = "Private endpoints subnet ID"
  value       = azurerm_subnet.private_endpoints.id
}

output "private_dns_zone_ids" {
  description = "Map of private DNS zone names to resource IDs"
  value       = { for k, v in azurerm_private_dns_zone.zones : k => v.id }
}

output "dns_resolver_id" {
  description = "DNS Private Resolver resource ID (if deployed)"
  value       = var.enable_dns_resolver ? azurerm_private_dns_resolver.main[0].id : null
}

output "dns_inbound_ip" {
  description = "DNS resolver inbound endpoint IP (for on-premises forwarding)"
  value       = var.enable_dns_resolver ? azurerm_private_dns_resolver_inbound_endpoint.main[0].ip_configurations[0].private_ip_address : null
}

output "key_vault_id" {
  description = "Key Vault resource ID"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "Key Vault URI"
  value       = azurerm_key_vault.main.vault_uri
}

output "storage_account_name" {
  description = "Storage account name"
  value       = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}
