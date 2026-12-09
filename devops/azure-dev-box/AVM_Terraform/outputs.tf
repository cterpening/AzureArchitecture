output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "dev_center_id" {
  value = module.devcenter_main.resource_id
}

output "project_id" {
  value = azurerm_dev_center_project.main.id
}
