output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "eventgrid_topic_id" {
  value = azurerm_eventgrid_topic.main.id
}

output "eventgrid_topic_endpoint" {
  value = azurerm_eventgrid_topic.main.endpoint
}