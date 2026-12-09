output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "purview_account_name" {
  value = module.purview_main.name
}

output "purview_catalog_endpoint" {
  value = data.azapi_resource.purview_main.output.properties.endpoints.catalog
}

output "purview_scan_endpoint" {
  value = data.azapi_resource.purview_main.output.properties.endpoints.scan
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}
