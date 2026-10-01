output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "data_share_account_name" {
  description = "Name of the Data Share account."
  value       = azurerm_data_share_account.main.name
}

output "data_share_name" {
  description = "Name of the Data Share."
  value       = azurerm_data_share.main.name
}

output "storage_account_name" {
  description = "Name of the backing storage account."
  value       = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = try(azurerm_log_analytics_workspace.main[0].id, null)
}