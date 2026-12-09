output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "swift_vnet_id" {
  value = azurerm_virtual_network.swift.id
}

output "service_bus_namespace_name" {
  value = nonsensitive(module.bus_main.resource.name)
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
