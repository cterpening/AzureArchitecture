output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "batch_account_name" {
  value = nonsensitive(module.batch_main.resource.name)
}

output "batch_account_endpoint" {
  value = nonsensitive(module.batch_main.resource.account_endpoint)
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
