# ---------------------------------------------------------------------------
# Cosmos DB — warm path device state and recent event storage
# ---------------------------------------------------------------------------

resource "azurerm_cosmosdb_account" "main" {
  name                = "cosmos-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  consistency_policy {
    consistency_level       = var.cosmosdb_consistency_level
    max_interval_in_seconds = var.cosmosdb_consistency_level == "BoundedStaleness" ? 300 : null
    max_staleness_prefix    = var.cosmosdb_consistency_level == "BoundedStaleness" ? 100000 : null
  }

  geo_location {
    location          = azurerm_resource_group.main.location
    failover_priority = 0
  }

  backup {
    type                = "Periodic"
    interval_in_minutes = 240
    retention_in_hours  = 8
    storage_redundancy  = "Local"
  }

  tags = local.common_tags
}

# Database for IoT data
resource "azurerm_cosmosdb_sql_database" "iot" {
  name                = "iotdb"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
}

# Container for device state (latest telemetry per device)
resource "azurerm_cosmosdb_sql_container" "device_state" {
  name                = "device-state"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.iot.name
  partition_key_path  = "/deviceId"
  throughput          = var.cosmosdb_throughput

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }

    excluded_path {
      path = "/telemetry/?"
    }
  }

  # TTL: auto-expire state documents after 30 days (overridable per-document)
  default_ttl = 2592000
}

# Container for device events (time-series event log)
resource "azurerm_cosmosdb_sql_container" "device_events" {
  name                = "device-events"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.iot.name
  partition_key_path  = "/deviceId"
  throughput          = var.cosmosdb_throughput

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }

  # TTL: auto-expire event documents after 7 days (use cold storage for long-term)
  default_ttl = 604800
}

# Diagnostic settings — Cosmos DB
resource "azurerm_monitor_diagnostic_setting" "cosmosdb" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-cosmos-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_cosmosdb_account.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log { category = "DataPlaneRequests" }
  enabled_log { category = "QueryRuntimeStatistics" }
  enabled_log { category = "PartitionKeyStatistics" }
  enabled_log { category = "PartitionKeyRUConsumption" }
  enabled_log { category = "ControlPlaneRequests" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
