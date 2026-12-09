output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "network_manager_id" {
  value = module.manager_main.resource_id
}
