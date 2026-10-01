# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "law" {
  count = var.enable_monitoring ? 1 : 0
  name                = "law-${local.prefix}"
  location            = local.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_user_assigned_identity" "aca_identity" {
  count = var.enable_monitoring ? 1 : 0
  name                = "id-${local.prefix}-aca"
  location            = local.location
  resource_group_name = azurerm_resource_group.rg.name
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count = var.enable_monitoring ? 1 : 0
  name                       = "diag-container-apps-dapr"
  target_resource_id         = azurerm_container_app.order_processor.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}