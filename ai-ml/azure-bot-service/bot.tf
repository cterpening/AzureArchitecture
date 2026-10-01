###############################################################################
# Log Analytics + App Insights for bot telemetry
###############################################################################
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_application_insights" "main" {
  name                = local.app_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.tags
}

###############################################################################
# Azure Bot Service (Bot Channels Registration)
# Note: Azure Bot Service requires a pre-created Microsoft App ID (AAD app registration)
###############################################################################
resource "azurerm_bot_channels_registration" "main" {
  name                = local.bot_name
  location            = "global"
  resource_group_name = azurerm_resource_group.main.name
  sku                 = var.sku
  microsoft_app_id    = var.microsoft_app_id
  endpoint            = var.endpoint

  developer_app_insights_key            = azurerm_application_insights.main.instrumentation_key
  developer_app_insights_api_key        = azurerm_application_insights.main.instrumentation_key
  developer_app_insights_application_id = azurerm_application_insights.main.app_id

  tags = local.tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-bot-${var.workload}-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-bot"
  target_resource_id         = azurerm_bot_channels_registration.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
