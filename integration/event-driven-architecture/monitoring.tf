# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

# Application Insights
resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"
  tags                = local.common_tags
}

# Diagnostic Settings - Service Bus
resource "azurerm_monitor_diagnostic_setting" "service_bus" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-servicebus-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_servicebus_namespace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "OperationalLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Diagnostic Settings - Function App
resource "azurerm_monitor_diagnostic_setting" "function_app" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-func-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_linux_function_app.eventgrid_processor.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "FunctionAppLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Diagnostic Settings - Event Grid Topic
resource "azurerm_monitor_diagnostic_setting" "event_grid" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-evgt-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_eventgrid_topic.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "DeliveryFailures"
  }

  enabled_log {
    category = "PublishFailures"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}