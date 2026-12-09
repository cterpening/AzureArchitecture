# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

module "waf_action_group" {
  source  = "Azure/avm-res-insights-actiongroup/azurerm"
  version = "0.3.0"

  count            = var.enable_monitoring ? 1 : 0
  name             = "ag-waf-${var.environment}"
  parent_id        = azurerm_resource_group.main.id
  location         = "global"
  short_name       = "wafag"
  tags             = local.tags
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_monitor_diagnostic_setting" "log_analytics_diagnostics" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-${var.workload}-${var.environment}"
  target_resource_id         = azurerm_log_analytics_workspace.main[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_metric {
    category = "AllMetrics"
  }
}
