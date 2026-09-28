output "resource_group_name" {
  description = "Resource group name."
  value       = azurerm_resource_group.main.name
}

output "databricks_workspace_url" {
  description = "Databricks workspace URL."
  value       = "https://${azurerm_databricks_workspace.main.workspace_url}"
}

output "databricks_workspace_id" {
  description = "Databricks workspace resource ID."
  value       = azurerm_databricks_workspace.main.id
}

output "storage_account_name" {
  description = "ADLS Gen2 storage account name for Unity Catalog metastore."
  value       = azurerm_storage_account.unity.name
}

output "unity_catalog_filesystem" {
  description = "ADLS Gen2 filesystem for Unity Catalog."
  value       = azurerm_storage_data_lake_gen2_filesystem.unity.name
}

output "vnet_id" {
  description = "VNet resource ID."
  value       = azurerm_virtual_network.main.id
}
