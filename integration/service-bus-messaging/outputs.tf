output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "service_bus_endpoint" {
  value = azurerm_servicebus_namespace.main.endpoint
}

output "identity_client_id" {
  value = azurerm_user_assigned_identity.main.client_id
}