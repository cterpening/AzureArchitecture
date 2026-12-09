# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-aks-fleet-manager"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

data "azurerm_monitor_diagnostic_categories" "workload" {
  count       = var.enable_monitoring ? 1 : 0
  resource_id = azurerm_kubernetes_fleet_manager.main.id
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-aks-fleet-manager"
  target_resource_id         = azurerm_kubernetes_fleet_manager.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "kube-audit"
  }

  dynamic "enabled_log" {
    for_each = setsubtract(toset(data.azurerm_monitor_diagnostic_categories.workload[0].log_category_types), ["kube-audit"])
    content {
      category = enabled_log.value
    }
  }

  dynamic "metric" {
    for_each = contains(data.azurerm_monitor_diagnostic_categories.workload[0].metrics, "AllMetrics") ? ["AllMetrics"] : []
    content {
      category = metric.value
      enabled  = true
    }
  }
}