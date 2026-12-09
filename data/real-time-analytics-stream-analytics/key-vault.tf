# Key Vault
resource "azurerm_key_vault" "main" {
  count = var.enable_key_vault ? 1 : 0

  name                       = local.key_vault_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  rbac_authorization_enabled = false
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  access_policy {
    tenant_id = data.azurerm_client_config.current.tenant_id
    object_id = data.azurerm_client_config.current.object_id

    secret_permissions = [
      "Get",
      "List",
      "Set",
      "Delete",
      "Purge",
      "Recover"
    ]
  }

  tags = local.common_tags
}

# Secret - Event Hub Connection String
resource "azurerm_key_vault_secret" "eventhub_connection_string" {
  count = var.enable_key_vault ? 1 : 0

  name         = "eventhub-connection-string"
  value        = azurerm_eventhub_authorization_rule.producer.primary_connection_string
  key_vault_id = azurerm_key_vault.main[0].id
}

# Secret - SQL Connection String
resource "azurerm_key_vault_secret" "sql_connection_string" {
  count = var.enable_key_vault && var.enable_sql_output ? 1 : 0

  name         = "sql-connection-string"
  value        = "Server=tcp:${azurerm_mssql_server.main[0].fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.main[0].name};Persist Security Info=False;User ID=${local.sql_admin_login};Password=${azurerm_mssql_server.main[0].administrator_login_password};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.main[0].id
}

# Secret - Storage Account Key
resource "azurerm_key_vault_secret" "storage_account_key" {
  count = var.enable_key_vault ? 1 : 0

  name         = "storage-account-key"
  value        = azurerm_storage_account.main.primary_access_key
  key_vault_id = azurerm_key_vault.main[0].id
}

# Secret - Storage Connection String
resource "azurerm_key_vault_secret" "storage_connection_string" {
  count = var.enable_key_vault ? 1 : 0

  name         = "storage-connection-string"
  value        = azurerm_storage_account.main.primary_connection_string
  key_vault_id = azurerm_key_vault.main[0].id
}

# Secret - Application Insights Instrumentation Key
resource "azurerm_key_vault_secret" "app_insights_key" {
  count = var.enable_key_vault && (var.enable_monitoring && var.enable_diagnostics) ? 1 : 0

  name         = "app-insights-instrumentation-key"
  value        = azurerm_application_insights.main[0].instrumentation_key
  key_vault_id = azurerm_key_vault.main[0].id
}

# Diagnostic Settings for Key Vault
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count = var.enable_key_vault && (var.enable_monitoring && var.enable_diagnostics) ? 1 : 0

  name                       = "keyvault-diagnostics"
  target_resource_id         = azurerm_key_vault.main[0].id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}