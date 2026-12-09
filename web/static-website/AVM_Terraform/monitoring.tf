moved {
  from = azurerm_log_analytics_workspace.main
  to   = azurerm_log_analytics_workspace.main[0]
}

resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "${var.resource_prefix}-law-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = var.tags
}

# Application Insights (Optional)
resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring && var.enable_application_insights ? 1 : 0
  name                = "${var.resource_prefix}-ai-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = var.tags
}
resource "azurerm_user_assigned_identity" "main" {
  name                = "id-static-website"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "site" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "site"
  target_resource_id         = nonsensitive(module.site_main.resource_id)
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "StaticSiteDiagnosticLogs"
  }

  enabled_log {
    category = "StaticSiteHttpLogs"
  }
}
