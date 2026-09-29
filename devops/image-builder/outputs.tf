output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "gallery_name" {
  value = azurerm_shared_image_gallery.main.name
}

output "image_template_deployment_id" {
  value = azurerm_resource_group_template_deployment.image_template.id
}
