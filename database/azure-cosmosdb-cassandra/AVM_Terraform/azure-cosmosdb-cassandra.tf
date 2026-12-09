# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cosmos_main" {
  source  = "Azure/avm-res-documentdb-databaseaccount/azurerm"
  version = "0.13.0"

  name                = "cosmos-cassandra-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  capabilities = [{
    name = "EnableCassandra"
  }]
  consistency_policy = {
    consistency_level       = "BoundedStaleness"
    max_interval_in_seconds = 300
    max_staleness_prefix    = 100000
  }
  geo_locations = [{
    location          = azurerm_resource_group.main.location
    failover_priority = 0
    zone_redundant    = false
    }, {
    location          = "westus2"
    failover_priority = 1
    zone_redundant    = false
  }]
  backup                             = { type = "Periodic", tier = null }
  local_authentication_disabled      = false
  public_network_access_enabled      = true
  automatic_failover_enabled         = false
  access_key_metadata_writes_enabled = true
  enable_telemetry                   = false
}

resource "azurerm_cosmosdb_cassandra_keyspace" "main" {
  name                = "ks${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
  throughput          = 400
}
