output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "synapse_workspace_id" {
  value = azurerm_synapse_workspace.main.id
}

output "synapse_principal_id" {
  value = azurerm_synapse_workspace.main.identity[0].principal_id
}