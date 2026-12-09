# Role assignment: App Service managed identity to Key Vault
resource "azurerm_role_assignment" "app_service_kv_secrets_user" {
  count = var.enable_key_vault ? 1 : 0

  scope                = azurerm_key_vault.main[0].id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role assignment: Deployment slot managed identity to Key Vault
resource "azurerm_role_assignment" "slot_kv_secrets_user" {
  count = var.enable_key_vault && var.enable_deployment_slots ? 1 : 0

  scope                = azurerm_key_vault.main[0].id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_web_app_slot.staging[0].identity[0].principal_id
}

# Role assignment: Current user as Key Vault Administrator (for secret creation)
resource "azurerm_role_assignment" "current_user_kv_admin" {
  count = var.enable_key_vault ? 1 : 0

  scope                = azurerm_key_vault.main[0].id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Role assignment: App Service managed identity to Storage Account
resource "azurerm_role_assignment" "app_service_storage_blob_contributor" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# Role assignment: App Service managed identity to SQL Database
resource "azurerm_role_assignment" "app_service_sql_db_contributor" {
  scope                = azurerm_mssql_database.main.id
  role_definition_name = "SQL DB Contributor"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}