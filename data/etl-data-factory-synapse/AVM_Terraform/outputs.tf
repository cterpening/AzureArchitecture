output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "data_factory_name" {
  value = module.factory_main.resource.name
}

output "synapse_workspace_name" {
  value = azurerm_synapse_workspace.main.name
}
