# ---------------------------------------------------------------------------
# Event Hubs — message fan-out from IoT Hub routing
# ---------------------------------------------------------------------------

resource "azurerm_eventhub_namespace" "main" {
  name                     = "evhns-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  sku                      = var.eventhub_sku
  capacity                 = var.eventhub_capacity
  auto_inflate_enabled     = var.eventhub_sku == "Standard" ? true : false
  maximum_throughput_units = var.eventhub_sku == "Standard" ? 10 : null
  tags                     = local.common_tags
}

# Telemetry hub: receives device-to-cloud messages routed from IoT Hub
resource "azurerm_eventhub" "telemetry" {
  name                = "evh-telemetry"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = var.eventhub_message_retention_days
}

# Alerts hub: receives alert events from Stream Analytics
resource "azurerm_eventhub" "alerts" {
  name                = "evh-alerts"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 2
  message_retention   = var.eventhub_message_retention_days
}

# Consumer group for Stream Analytics
resource "azurerm_eventhub_consumer_group" "stream_analytics" {
  name                = "cg-streamanalytics"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.telemetry.name
  resource_group_name = azurerm_resource_group.main.name
}

# Consumer group for Azure Functions
resource "azurerm_eventhub_consumer_group" "functions" {
  name                = "cg-functions"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.telemetry.name
  resource_group_name = azurerm_resource_group.main.name
}

# Authorization rule for IoT Hub to send messages
resource "azurerm_eventhub_authorization_rule" "iothub_send" {
  name                = "ar-iothub-send"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.telemetry.name
  resource_group_name = azurerm_resource_group.main.name
  listen              = false
  send                = true
  manage              = false
}

# Authorization rule for Stream Analytics to listen
resource "azurerm_eventhub_authorization_rule" "streamanalytics_listen" {
  name                = "ar-streamanalytics-listen"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.telemetry.name
  resource_group_name = azurerm_resource_group.main.name
  listen              = true
  send                = false
  manage              = false
}

# Diagnostic settings — Event Hubs namespace
resource "azurerm_monitor_diagnostic_setting" "eventhub_namespace" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-evhns-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_eventhub_namespace.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log { category = "ArchiveLogs" }
  enabled_log { category = "OperationalLogs" }
  enabled_log { category = "AutoScaleLogs" }
  enabled_log { category = "KafkaCoordinatorLogs" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
