# ---------------------------------------------------------------------------
# Monitoring — Log Analytics workspace and Application Insights
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days

  tags = local.common_tags
}

resource "azurerm_application_insights" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main[0].id
  application_type    = "web"

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# Alerts — device connectivity and stream processing health
# ---------------------------------------------------------------------------

resource "azurerm_monitor_action_group" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "ag-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "iot-alerts"

  tags = local.common_tags
}

# Alert: IoT Hub connection failures spike
resource "azurerm_monitor_metric_alert" "iothub_connection_failures" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-iothub-conn-failures-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_iothub.main.id]
  description         = "IoT Hub device connection failures exceeded threshold"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.Devices/IotHubs"
    metric_name      = "d2c.telemetry.ingress.allProtocol"
    aggregation      = "Total"
    operator         = "LessThan"
    threshold        = 1
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}

# Alert: Stream Analytics input events drop to zero (possible pipeline stall)
resource "azurerm_monitor_metric_alert" "asa_input_events" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-asa-no-input-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_stream_analytics_job.main.id]
  description         = "Stream Analytics received zero input events — possible IoT Hub or routing issue"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.StreamAnalytics/streamingjobs"
    metric_name      = "InputEvents"
    aggregation      = "Total"
    operator         = "LessThan"
    threshold        = 1
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}

# Alert: Stream Analytics runtime errors
resource "azurerm_monitor_metric_alert" "asa_errors" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-asa-errors-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_stream_analytics_job.main.id]
  description         = "Stream Analytics job has runtime errors"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.StreamAnalytics/streamingjobs"
    metric_name      = "Errors"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 0
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}

# Alert: Event Hubs throttled requests
resource "azurerm_monitor_metric_alert" "eventhub_throttled" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-evh-throttled-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_eventhub_namespace.main.id]
  description         = "Event Hubs namespace is throttling requests"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.EventHub/namespaces"
    metric_name      = "ThrottledRequests"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 0
  }

  action {
    action_group_id = azurerm_monitor_action_group.main[0].id
  }

  tags = local.common_tags
}
