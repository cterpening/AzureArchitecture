output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "batch_account_name" {
  value = azurerm_batch_account.main.name
}

output "batch_account_endpoint" {
  value = azurerm_batch_account.main.account_endpoint
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}

output "render_pool_name" {
  value = azurerm_batch_pool.render.name
}

output "log_analytics_workspace_id" {
  value = try(azurerm_log_analytics_workspace.main[0].id, null)
}