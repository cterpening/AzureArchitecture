# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "nhns_diag" {
  count              = var.enable_monitoring && var.namespace_log_storage_account_id != null ? 1 : 0
  name               = "diag-nhns-${local.resource_suffix}"
  target_resource_id = azurerm_notification_hub_namespace.main.id
  storage_account_id = var.namespace_log_storage_account_id

  enabled_log {
    category = "OperationalLogs"
  }
}

resource "azurerm_monitor_diagnostic_setting" "hub_metrics" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-hub-metrics-${local.resource_suffix}"
  target_resource_id         = azurerm_notification_hub.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-notification-hubs-mobile-push"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}