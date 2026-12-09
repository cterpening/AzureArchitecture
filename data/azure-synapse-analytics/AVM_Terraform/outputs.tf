output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "synapse_workspace_id" {
  value = module.synapse_main.resource_id
}

output "synapse_principal_id" {
  value = module.synapse_main.synapse_workspace_identity_principal_id
}
