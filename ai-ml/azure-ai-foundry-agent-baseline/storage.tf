# ---------------------------------------------------------------------------
# Storage Account — Azure AI Hub backing store
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags
}

resource "azurerm_storage_container" "agent_artifacts" {
  name                  = "agent-artifacts"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

# Grant AI Hub managed identity access to storage
resource "azurerm_role_assignment" "identity_storage_blob" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}
