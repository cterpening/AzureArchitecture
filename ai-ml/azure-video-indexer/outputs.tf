output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "video_indexer_deployment_id" {
  value = azurerm_resource_group_template_deployment.video_indexer.id
}