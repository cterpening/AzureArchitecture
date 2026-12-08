# Event Hubs Namespace
resource "azurerm_eventhub_namespace" "main" {
  name                     = local.event_hub_namespace_name
  location                 = azurerm_resource_group.main.location
  resource_group_name      = azurerm_resource_group.main.name
  sku                      = var.event_hub_sku
  capacity                 = var.event_hub_capacity
  auto_inflate_enabled     = var.enable_event_hub_auto_inflate
  maximum_throughput_units = var.enable_event_hub_auto_inflate ? var.event_hub_maximum_throughput_units : null

  tags = local.common_tags
}

# Event Hub
resource "azurerm_eventhub" "input" {
  name                = local.event_hub_name
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = var.event_hub_partition_count
  message_retention   = var.event_hub_retention_days
}

# Consumer Group for Stream Analytics
resource "azurerm_eventhub_consumer_group" "stream_analytics" {
  name                = local.event_hub_consumer_group
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.input.name
  resource_group_name = azurerm_resource_group.main.name
}

# Authorization Rule for Stream Analytics (Listen only)
resource "azurerm_eventhub_authorization_rule" "stream_analytics" {
  name                = "stream-analytics-listen"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.input.name
  resource_group_name = azurerm_resource_group.main.name

  listen = true
  send   = false
  manage = false
}

# Authorization Rule for Producers (Send only)
resource "azurerm_eventhub_authorization_rule" "producer" {
  name                = "producer-send"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.input.name
  resource_group_name = azurerm_resource_group.main.name

  listen = false
  send   = true
  manage = false
}

# Diagnostic Settings for Event Hub Namespace
resource "azurerm_monitor_diagnostic_setting" "eventhub_namespace" {
  count = (var.enable_monitoring && var.enable_diagnostics) ? 1 : 0

  name                       = "eventhub-diagnostics"
  target_resource_id         = azurerm_eventhub_namespace.main.id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "ArchiveLogs"
  }

  enabled_log {
    category = "OperationalLogs"
  }

  enabled_log {
    category = "AutoScaleLogs"
  }

  enabled_log {
    category = "KafkaCoordinatorLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}