# Get current client configuration
data "azurerm_client_config" "current" {}

# Key Vault
resource "azurerm_key_vault" "main" {
  count = var.enable_key_vault ? 1 : 0

  name                       = local.key_vault_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 90
  purge_protection_enabled   = var.environment == "prod" ? true : false

  enable_rbac_authorization = true

  network_acls {
    bypass         = "AzureServices"
    default_action = "Allow"
  }

  tags = local.common_tags
}

# Key Vault Secret: SQL Connection String
resource "azurerm_key_vault_secret" "sql_connection_string" {
  count = var.enable_key_vault ? 1 : 0

  name         = local.sql_connection_string_secret_name
  value        = "Server=tcp:${azurerm_mssql_server.main.fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.main.name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=${var.sql_admin_password};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.main[0].id

  depends_on = [
    azurerm_role_assignment.current_user_kv_admin
  ]
}

# Key Vault Secret: Application Insights Instrumentation Key
resource "azurerm_key_vault_secret" "app_insights_key" {
  count = var.enable_key_vault && var.enable_monitoring ? 1 : 0

  name         = local.app_insights_key_secret_name
  value        = one(azurerm_application_insights.main[*].instrumentation_key)
  key_vault_id = azurerm_key_vault.main[0].id

  depends_on = [
    azurerm_role_assignment.current_user_kv_admin
  ]
}

# Key Vault Secret: Storage Connection String
resource "azurerm_key_vault_secret" "storage_connection_string" {
  count = var.enable_key_vault ? 1 : 0

  name         = local.storage_connection_string_secret_name
  value        = azurerm_storage_account.main.primary_connection_string
  key_vault_id = azurerm_key_vault.main[0].id

  depends_on = [
    azurerm_role_assignment.current_user_kv_admin
  ]
}

# Diagnostic settings for Key Vault
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count = var.enable_key_vault && var.enable_monitoring ? 1 : 0

  name                       = "${local.key_vault_name}-diagnostics"
  target_resource_id         = azurerm_key_vault.main[0].id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}