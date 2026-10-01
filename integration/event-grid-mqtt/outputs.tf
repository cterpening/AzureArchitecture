output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "eventgrid_namespace_id" {
  value = jsondecode(azurerm_resource_group_template_deployment.eventgrid_namespace.output_content).namespaceId.value
}

output "eventhub_namespace_id" {
  value = azurerm_eventhub_namespace.ehn.id
}