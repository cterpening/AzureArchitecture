output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "storage_account_name" {
  value = module.storage_main.name
}

output "management_policy_id" {
  value = azurerm_storage_management_policy.main.id
}
