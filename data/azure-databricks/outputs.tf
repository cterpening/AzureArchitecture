output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "databricks_workspace_id" {
  value = azurerm_databricks_workspace.main.id
}

output "workspace_url" {
  value = azurerm_databricks_workspace.main.workspace_url
}