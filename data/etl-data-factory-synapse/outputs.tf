output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "data_factory_name" {
  value = azurerm_data_factory.main.name
}

output "synapse_workspace_name" {
  value = azurerm_synapse_workspace.main.name
}