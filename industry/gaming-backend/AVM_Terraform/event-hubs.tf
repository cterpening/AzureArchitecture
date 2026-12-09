resource "azurerm_eventhub_namespace" "main" {
  name                = local.eventhub_ns_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = var.eventhub_sku
  capacity            = var.eventhub_capacity

  auto_inflate_enabled     = var.eventhub_sku == "Standard" ? true : false
  maximum_throughput_units = var.eventhub_sku == "Standard" ? 10 : null

  tags = local.tags
}

# Telemetry hub — raw game events (kills, pickups, movements)
resource "azurerm_eventhub" "telemetry" {
  name                = "eh-telemetry"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = var.eventhub_partition_count
  message_retention   = var.eventhub_message_retention
}

# Matchmaking hub — player match requests and results
resource "azurerm_eventhub" "matchmaking" {
  name                = "eh-matchmaking"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = 1
}

# Audit hub — economy transactions, purchases, entitlement changes
resource "azurerm_eventhub" "audit" {
  name                = "eh-audit"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name
  partition_count     = 4
  message_retention   = 7
}

# ---------------------------------------------------------------------------
# Consumer groups
# ---------------------------------------------------------------------------

resource "azurerm_eventhub_consumer_group" "telemetry_analytics" {
  name                = "cg-analytics"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.telemetry.name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_eventhub_consumer_group" "telemetry_storage" {
  name                = "cg-storage"
  namespace_name      = azurerm_eventhub_namespace.main.name
  eventhub_name       = azurerm_eventhub.telemetry.name
  resource_group_name = azurerm_resource_group.main.name
}

# ---------------------------------------------------------------------------
# Authorization rules
# ---------------------------------------------------------------------------

resource "azurerm_eventhub_namespace_authorization_rule" "game_servers_send" {
  name                = "game-servers-send"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name

  listen = false
  send   = true
  manage = false
}

resource "azurerm_eventhub_namespace_authorization_rule" "analytics_listen" {
  name                = "analytics-listen"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.main.name

  listen = true
  send   = false
  manage = false
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "eventhub_ns" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-evhns"
  target_resource_id         = azurerm_eventhub_namespace.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "ArchiveLogs"
  }

  enabled_log {
    category = "OperationalLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
