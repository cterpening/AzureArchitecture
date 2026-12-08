output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "load_test_id" {
  description = "Resource ID of the Azure Load Testing resource"
  value       = azurerm_load_test.main.id
}

output "storage_account_name" {
  description = "Name of the storage account for JMX test scripts"
  value       = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}