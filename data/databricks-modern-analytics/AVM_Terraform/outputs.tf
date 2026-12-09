output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "databricks_workspace_url" {
  value = module.databricks_main.databricks_workspace_url
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}
