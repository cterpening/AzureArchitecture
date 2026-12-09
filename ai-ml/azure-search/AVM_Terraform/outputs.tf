output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "search_service_id" {
  value = module.search_main.resource_id
}

output "search_service_name" {
  value = nonsensitive(module.search_main.resource.name)
}

output "search_principal_id" {
  value = nonsensitive(module.search_main.resource.identity[0].principal_id)
}
