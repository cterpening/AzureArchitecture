# Azure Cosmos DB Account
resource "azurerm_cosmosdb_account" "main" {
  name                = local.cosmos_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  consistency_policy {
    consistency_level       = var.cosmos_consistency_level
    max_interval_in_seconds = 5
    max_staleness_prefix    = 100
  }

  geo_location {
    location          = local.location
    failover_priority = 0
  }

  # Enable automatic failover
  automatic_failover_enabled = true

  # Capabilities
  capabilities {
    name = "EnableServerless"
  }

  # Network configuration
  public_network_access_enabled     = !var.enable_private_endpoints
  is_virtual_network_filter_enabled = var.enable_private_endpoints

  dynamic "virtual_network_rule" {
    for_each = var.enable_private_endpoints ? [azurerm_subnet.cosmos[0].id] : []
    content {
      id = virtual_network_rule.value
    }
  }

  # Backup configuration
  backup {
    type                = "Continuous"
    interval_in_minutes = 240
    retention_in_hours  = 720
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

# Cosmos DB SQL Database
resource "azurerm_cosmosdb_sql_database" "main" {
  name                = "ChatHistory"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
}

# Cosmos DB SQL Container for chat sessions
resource "azurerm_cosmosdb_sql_container" "sessions" {
  name                = "sessions"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths = ["/userId"]

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }

    excluded_path {
      path = "/\"_etag\"/?"
    }
  }

  # TTL for automatic cleanup of old sessions (30 days)
  default_ttl = 2592000
}

# Cosmos DB SQL Container for chat messages
resource "azurerm_cosmosdb_sql_container" "messages" {
  name                = "messages"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths = ["/sessionId"]

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }

    excluded_path {
      path = "/\"_etag\"/?"
    }
  }

  # TTL for automatic cleanup of old messages (30 days)
  default_ttl = 2592000
}

# Private Endpoint for Cosmos DB (if enabled)
resource "azurerm_private_endpoint" "cosmos" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.cosmos_name}-pe"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints[0].id

  private_service_connection {
    name                           = "${local.cosmos_name}-psc"
    private_connection_resource_id = azurerm_cosmosdb_account.main.id
    is_manual_connection           = false
    subresource_names              = ["Sql"]
  }

  private_dns_zone_group {
    name                 = "cosmos-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.cosmos[0].id]
  }

  tags = local.common_tags
}

# Private DNS Zone for Cosmos DB (if enabled)
resource "azurerm_private_dns_zone" "cosmos" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "privatelink.documents.azure.com"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Link Private DNS Zone to VNet
resource "azurerm_private_dns_zone_virtual_network_link" "cosmos" {
  count                 = var.enable_private_endpoints ? 1 : 0
  name                  = "${local.cosmos_name}-dns-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.cosmos[0].name
  virtual_network_id    = azurerm_virtual_network.main[0].id
  tags                  = local.common_tags
}
