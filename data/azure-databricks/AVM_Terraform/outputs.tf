output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "databricks_workspace_id" {
  value = module.databricks_main.resource_id
}

output "workspace_url" {
  value = module.databricks_main.databricks_workspace_url
}
