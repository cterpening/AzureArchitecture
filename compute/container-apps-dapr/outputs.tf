output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "container_app_environment_id" {
  value = azurerm_container_app_environment.env.id
}

output "order_processor_fqdn" {
  value = azurerm_container_app.order_processor.latest_revision_fqdn
}

output "order_publisher_fqdn" {
  value = azurerm_container_app.order_publisher.latest_revision_fqdn
}