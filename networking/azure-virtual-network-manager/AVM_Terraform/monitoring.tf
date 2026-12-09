# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-azure-virtual-network-manager"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-azure-virtual-network-manager"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

data "azurerm_monitor_diagnostic_categories" "workload" {
  count       = var.enable_monitoring ? 1 : 0
  resource_id = module.manager_main.resource_id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-azure-virtual-network-manager"
  target_resource_id         = module.manager_main.resource_id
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
