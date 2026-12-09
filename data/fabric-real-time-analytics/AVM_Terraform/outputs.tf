output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "eventhub_namespace" {
  value = nonsensitive(module.namespace_main.resource.name)
}

output "storage_account_name" {
  value = azurerm_storage_account.main.name
}
