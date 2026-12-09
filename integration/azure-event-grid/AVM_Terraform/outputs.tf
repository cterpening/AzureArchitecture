output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "eventgrid_topic_id" {
  value = module.topic_main.resource_id
}

output "eventgrid_topic_endpoint" {
  value = data.azurerm_eventgrid_topic.main_export.endpoint
}
