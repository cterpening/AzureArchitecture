resource "azurerm_cosmosdb_account" "main" {
  name                = local.cosmos_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  consistency_policy {
    consistency_level       = var.cosmos_consistency_level
    max_interval_in_seconds = var.cosmos_consistency_level == "BoundedStaleness" ? 300 : null
    max_staleness_prefix    = var.cosmos_consistency_level == "BoundedStaleness" ? 100000 : null
  }

  geo_location {
    location          = azurerm_resource_group.main.location
    failover_priority = 0
  }

  dynamic "geo_location" {
    for_each = toset(var.cosmos_additional_regions)
    content {
      location          = geo_location.value
      failover_priority = index(var.cosmos_additional_regions, geo_location.value) + 1
    }
  }

  is_virtual_network_filter_enabled = false
  public_network_access_enabled     = true

  backup {
    type                = "Periodic"
    interval_in_minutes = 240
    retention_in_hours  = 720
    storage_redundancy  = "Geo"
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Databases and containers
# ---------------------------------------------------------------------------

resource "azurerm_cosmosdb_sql_database" "game" {
  name                = "game-db"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name

  autoscale_settings {
    max_throughput = 4000
  }
}

resource "azurerm_cosmosdb_sql_container" "players" {
  name                = "players"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.game.name
  partition_key_paths = ["/playerId"]

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }

    excluded_path {
      path = "/\"_etag\"/?"
    }
  }

  default_ttl = -1
}

resource "azurerm_cosmosdb_sql_container" "game_sessions" {
  name                = "game-sessions"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.game.name
  partition_key_paths = ["/sessionId"]
  default_ttl         = 86400 # sessions expire after 24 hours

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }
}

resource "azurerm_cosmosdb_sql_container" "leaderboard" {
  name                = "leaderboard"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.game.name
  partition_key_paths = ["/gameMode"]

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }

    composite_index {
      index {
        path  = "/gameMode"
        order = "Ascending"
      }
      index {
        path  = "/score"
        order = "Descending"
      }
    }
  }
}

resource "azurerm_cosmosdb_sql_container" "inventory" {
  name                = "inventory"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.game.name
  partition_key_paths = ["/playerId"]

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }
}
