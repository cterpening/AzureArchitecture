output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "purview_account_name" {
  value = azurerm_purview_account.main.name
}

output "purview_catalog_endpoint" {
  value = azurerm_purview_account.main.catalog_endpoint
}

output "purview_scan_endpoint" {
  value = azurerm_purview_account.main.scan_endpoint
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}