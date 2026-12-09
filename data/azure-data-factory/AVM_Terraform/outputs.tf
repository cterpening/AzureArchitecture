output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "data_factory_id" {
  value = module.factory_main.resource_id
}

output "data_factory_principal_id" {
  value = module.factory_main.resource.identity[0].principal_id
}
