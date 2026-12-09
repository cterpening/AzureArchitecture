# Key Vault for secrets management
resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = local.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  rbac_authorization_enabled = false
  sku_name                   = var.key_vault_sku
  soft_delete_retention_days = var.key_vault_soft_delete_retention_days
  purge_protection_enabled   = true

  network_acls {
    default_action             = var.enable_vnet_integration ? "Deny" : "Allow"
    bypass                     = "AzureServices"
    ip_rules                   = var.allowed_ip_ranges
    virtual_network_subnet_ids = var.enable_vnet_integration ? [azurerm_subnet.batch[0].id] : []
  }

  tags = local.common_tags
}

# Access Policy for Batch Account
resource "azurerm_key_vault_access_policy" "batch" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_batch_account.main.identity[0].principal_id

  secret_permissions = [
    "Get",
    "List"
  ]
}

# Access Policy for Batch Pool Identity
resource "azurerm_key_vault_access_policy" "batch_pool" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_user_assigned_identity.batch_pool.principal_id

  secret_permissions = [
    "Get",
    "List"
  ]
}

# Access Policy for current user/service principal (for management)
resource "azurerm_key_vault_access_policy" "current" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  secret_permissions = [
    "Get",
    "List",
    "Set",
    "Delete",
    "Purge",
    "Recover"
  ]

  key_permissions = [
    "Get",
    "List",
    "Create",
    "Delete",
    "Purge",
    "Recover"
  ]
}

# Store Storage Account Key in Key Vault
resource "azurerm_key_vault_secret" "storage_key" {
  name         = "storage-account-key"
  value        = azurerm_storage_account.main.primary_access_key
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [
    azurerm_key_vault_access_policy.current
  ]
}

# Store Storage Account Connection String in Key Vault
resource "azurerm_key_vault_secret" "storage_connection_string" {
  name         = "storage-connection-string"
  value        = azurerm_storage_account.main.primary_connection_string
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [
    azurerm_key_vault_access_policy.current
  ]
}

# Key Vault Diagnostic Settings
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count = var.enable_monitoring && (var.enable_diagnostic_settings) ? 1 : 0

  name                       = "diag-keyvault"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "AuditEvent"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}