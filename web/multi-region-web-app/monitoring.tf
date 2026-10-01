# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "${var.resource_prefix}-law-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = var.tags
}

# Regional Application Insights
resource "azurerm_application_insights" "regional" {
  for_each = var.enable_monitoring ? local.regions : {}

  name                = "${var.resource_prefix}-${each.key}-ai-${random_string.suffix.result}"
  location            = each.value.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = merge(var.tags, { RegionRole = each.key })
}

# Diagnostic Settings - Regional App Services
resource "azurerm_monitor_diagnostic_setting" "app_service" {
  for_each = var.enable_monitoring ? local.regions : {}

  name                       = "${var.resource_prefix}-${each.key}-app-diag"
  target_resource_id         = azurerm_linux_web_app.regional[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "AppServiceHTTPLogs"
  }

  enabled_log {
    category = "AppServiceAppLogs"
  }

  enabled_log {
    category = "AppServiceAuditLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
