# ============================================================================
# Key Vault Resources
# ============================================================================

# Key Vault
resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  rbac_authorization_enabled = true

  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }

  tags = local.common_tags
}

# Store Event Grid Key in Key Vault
resource "azurerm_key_vault_secret" "eventgrid_key" {
  name         = "EventGridKey"
  value        = data.azurerm_eventgrid_topic.main_export.primary_access_key
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [
    azurerm_role_assignment.keyvault_secrets_eg,
    azurerm_role_assignment.keyvault_secrets_sb
  ]
}

# Store Service Bus Connection String in Key Vault
resource "azurerm_key_vault_secret" "servicebus_connection" {
  name         = "ServiceBusConnectionString"
  value        = azurerm_servicebus_namespace.main.default_primary_connection_string
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [
    azurerm_role_assignment.keyvault_secrets_eg,
    azurerm_role_assignment.keyvault_secrets_sb
  ]
}
