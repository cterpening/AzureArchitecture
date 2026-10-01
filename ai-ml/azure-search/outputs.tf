output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "search_service_id" {
  value = azurerm_search_service.main.id
}

output "search_service_name" {
  value = azurerm_search_service.main.name
}

output "search_principal_id" {
  value = azurerm_search_service.main.identity[0].principal_id
}