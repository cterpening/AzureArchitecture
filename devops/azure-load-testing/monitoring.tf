# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

data "azurerm_monitor_diagnostic_categories" "workload" {
  count       = var.enable_monitoring ? 1 : 0
  resource_id = azurerm_load_test.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-azure-load-testing"
  target_resource_id         = azurerm_load_test.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  dynamic "metric" {
    for_each = contains(data.azurerm_monitor_diagnostic_categories.workload[0].metrics, "AllMetrics") ? ["AllMetrics"] : []
    content {
      category = metric.value
      enabled  = true
    }
  }
}