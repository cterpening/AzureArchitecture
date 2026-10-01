output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "hci_cluster_id" {
  value = azurerm_stack_hci_cluster.main.id
}

output "key_vault_uri" {
  value = azurerm_key_vault.main.vault_uri
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}