resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = local.log_analytics_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_application_insights" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = local.application_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = local.common_tags
}

# Diagnostic Settings - Storage Account
resource "azurerm_monitor_diagnostic_setting" "storage" {
  count = var.enable_monitoring ? 1 : 0

  name                       = "diag-storage-${var.project_name}-${var.environment}"
  target_resource_id         = "${azurerm_storage_account.main.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  enabled_log {
    category = "StorageDelete"
  }

  metric {
    category = "Transaction"
    enabled  = true
  }
}

# Diagnostic Settings - Key Vault (only when KV is enabled)
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count = var.enable_monitoring && var.enable_key_vault ? 1 : 0

  name                       = "diag-kv-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_key_vault.main[0].id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_user_assigned_identity" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "id-data-lake"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}
