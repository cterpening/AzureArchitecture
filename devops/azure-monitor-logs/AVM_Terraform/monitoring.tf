# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

module "workspace_main" {
  source  = "Azure/avm-res-operationalinsights-workspace/azurerm"
  version = "0.7.0"
  count   = var.enable_monitoring ? 1 : 0

  name                                      = "log-central-${var.environment}"
  tags                                      = local.tags
  enable_telemetry                          = var.enable_avm_telemetry
  parent_id                                 = azurerm_resource_group.main.id
  location                                  = azurerm_resource_group.main.location
  log_analytics_workspace_sku               = "PerGB2018"
  log_analytics_workspace_retention_in_days = 90
}

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-azure-monitor-logs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-azure-monitor-logs"
  target_resource_id         = module.workspace_main[0].resource_id
  log_analytics_workspace_id = module.workspace_main[0].resource_id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
