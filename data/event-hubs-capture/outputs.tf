output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "eventhub_namespace_name" {
  value = azurerm_eventhub_namespace.main.name
}

output "eventhub_name" {
  value = azurerm_eventhub.main.name
}

output "adls_account_name" {
  value = azurerm_storage_account.adls.name
}

output "adls_dfs_endpoint" {
  value = azurerm_storage_account.adls.primary_dfs_endpoint
}
