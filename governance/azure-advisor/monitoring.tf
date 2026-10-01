# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  count = var.enable_monitoring ? 1 : 0
  name                = "id-azure-advisor"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count = var.enable_monitoring ? 1 : 0
  name                       = "diag-azure-advisor"
  target_resource_id         = azurerm_advisor_recommendations.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}