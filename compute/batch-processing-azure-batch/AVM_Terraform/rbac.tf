# Grant Batch Account access to Storage Account
resource "azurerm_role_assignment" "batch_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = nonsensitive(module.batch_main.resource.identity[0].principal_id)
}

# Grant Batch Pool Identity access to Storage Account
resource "azurerm_role_assignment" "batch_pool_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.batch_pool.principal_id
}

# Grant Batch Pool Identity access to Key Vault (via access policy, not RBAC)
# Access policies are defined in key-vault.tf
