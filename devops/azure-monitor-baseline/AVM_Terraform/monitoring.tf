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

resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "appi-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = local.common_tags
}

module "actiongroup_main" {
  source  = "Azure/avm-res-insights-actiongroup/azurerm"
  version = "0.3.0"
  count   = var.enable_monitoring ? 1 : 0

  name             = "ag-${var.project_name}-${local.resource_suffix}"
  tags             = local.common_tags
  enable_telemetry = var.enable_avm_telemetry
  parent_id        = azurerm_resource_group.main.id
  location         = "global"
  short_name       = "mon-alerts"
  email_receivers  = { operations = { name = "ops-team", email_address = var.alert_email, use_common_alert_schema = false } }
}

resource "azurerm_monitor_metric_alert" "cpu" {
  count                    = var.enable_monitoring ? 1 : 0
  name                     = "alert-cpu-${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  scopes                   = [azurerm_resource_group.main.id]
  target_resource_type     = "Microsoft.Compute/virtualMachines"
  target_resource_location = var.location
  description              = "High CPU usage alert"
  severity                 = 2

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  action {
    action_group_id = module.actiongroup_main[0].resource_id
  }
}

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-azure-monitor-baseline"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-azure-monitor-baseline"
  target_resource_id         = azurerm_log_analytics_workspace.main[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
