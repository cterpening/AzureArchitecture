# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "data_share_account" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-dsa-${local.resource_suffix}"
  target_resource_id         = azurerm_data_share_account.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "ShareSubscriptionOperations"
  }

  enabled_log {
    category = "ShareOperations"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}