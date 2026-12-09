# ---------------------------------------------------------------------------
# RBAC — role assignments for managed identities
# ---------------------------------------------------------------------------

# Function App → Storage Account (read/write telemetry and function state)
resource "azurerm_role_assignment" "functions_storage_blob" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_function_app.main.identity[0].principal_id
}

# Function App → Event Hubs namespace (receive from telemetry + alerts hubs)
resource "azurerm_role_assignment" "functions_eventhub_receiver" {
  scope                = azurerm_eventhub_namespace.main.id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = azurerm_linux_function_app.main.identity[0].principal_id
}

# Function App → Event Hubs namespace (send cloud-to-device commands via hub)
resource "azurerm_role_assignment" "functions_eventhub_sender" {
  scope                = azurerm_eventhub_namespace.main.id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = azurerm_linux_function_app.main.identity[0].principal_id
}

# Function App → Cosmos DB (read/write device events container)
resource "azurerm_role_assignment" "functions_cosmosdb" {
  scope                = azurerm_cosmosdb_account.main.id
  role_definition_name = "Cosmos DB Built-in Data Contributor"
  principal_id         = azurerm_linux_function_app.main.identity[0].principal_id
}

# Function App → Key Vault (read secrets at runtime)
resource "azurerm_role_assignment" "functions_keyvault_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_function_app.main.identity[0].principal_id
}

# Deploying principal → Key Vault (manage secrets during provisioning)
resource "azurerm_role_assignment" "deployer_keyvault_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}
