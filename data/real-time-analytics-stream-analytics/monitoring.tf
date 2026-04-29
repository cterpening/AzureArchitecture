# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_diagnostics ? 1 : 0

  name                = local.log_analytics_workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days

  tags = local.common_tags
}

# Application Insights
resource "azurerm_application_insights" "main" {
  count = var.enable_diagnostics ? 1 : 0

  name                = local.app_insights_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "other"

  tags = local.common_tags
}

# Action Group for Alerts
resource "azurerm_monitor_action_group" "main" {
  count = var.enable_alerts && length(var.alert_email_addresses) > 0 ? 1 : 0

  name                = "ag-stream-analytics-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "streamalert"

  dynamic "email_receiver" {
    for_each = var.alert_email_addresses
    content {
      name          = "email-${email_receiver.key}"
      email_address = email_receiver.value
    }
  }

  tags = local.common_tags
}

# Metric Alert - High Watermark Delay
resource "azurerm_monitor_metric_alert" "watermark_delay" {
  count = var.enable_alerts ? 1 : 0

  name                = "alert-watermark-delay-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_stream_analytics_job.main.id]
  description         = "Alert when watermark delay exceeds 5 minutes"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.StreamAnalytics/streamingjobs"
    metric_name      = "WatermarkDelay"
    aggregation      = "Maximum"
    operator         = "GreaterThan"
    threshold        = 300 # 5 minutes in seconds
  }

  dynamic "action" {
    for_each = length(var.alert_email_addresses) > 0 ? [1] : []
    content {
      action_group_id = azurerm_monitor_action_group.main[0].id
    }
  }

  tags = local.common_tags
}

# Metric Alert - Runtime Errors
resource "azurerm_monitor_metric_alert" "runtime_errors" {
  count = var.enable_alerts ? 1 : 0

  name                = "alert-runtime-errors-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_stream_analytics_job.main.id]
  description         = "Alert when runtime errors exceed threshold"
  severity            = 1
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.StreamAnalytics/streamingjobs"
    metric_name      = "Errors"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 10
  }

  dynamic "action" {
    for_each = length(var.alert_email_addresses) > 0 ? [1] : []
    content {
      action_group_id = azurerm_monitor_action_group.main[0].id
    }
  }

  tags = local.common_tags
}

# Metric Alert - High SU Utilization
resource "azurerm_monitor_metric_alert" "su_utilization" {
  count = var.enable_alerts ? 1 : 0

  name                = "alert-su-utilization-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_stream_analytics_job.main.id]
  description         = "Alert when SU utilization exceeds 90%"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.StreamAnalytics/streamingjobs"
    metric_name      = "ResourceUtilization"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 90
  }

  dynamic "action" {
    for_each = length(var.alert_email_addresses) > 0 ? [1] : []
    content {
      action_group_id = azurerm_monitor_action_group.main[0].id
    }
  }

  tags = local.common_tags
}

# Metric Alert - Output Failures
resource "azurerm_monitor_metric_alert" "output_failures" {
  count = var.enable_alerts ? 1 : 0

  name                = "alert-output-failures-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_stream_analytics_job.main.id]
  description         = "Alert when output failures occur"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.StreamAnalytics/streamingjobs"
    metric_name      = "DroppedOrAdjustedEvents"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 100
  }

  dynamic "action" {
    for_each = length(var.alert_email_addresses) > 0 ? [1] : []
    content {
      action_group_id = azurerm_monitor_action_group.main[0].id
    }
  }

  tags = local.common_tags
}

# Metric Alert - Event Hub Throttling
resource "azurerm_monitor_metric_alert" "eventhub_throttling" {
  count = var.enable_alerts ? 1 : 0

  name                = "alert-eventhub-throttling-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_eventhub_namespace.main.id]
  description         = "Alert when Event Hub throttling occurs"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.EventHub/namespaces"
    metric_name      = "ThrottledRequests"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 10
  }

  dynamic "action" {
    for_each = length(var.alert_email_addresses) > 0 ? [1] : []
    content {
      action_group_id = azurerm_monitor_action_group.main[0].id
    }
  }

  tags = local.common_tags
}