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

  name                = "cosmos-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  managed_identities  = { system_assigned = true }
  capabilities = [{
    name = "EnableMongo"
  }]
  consistency_policy = {
    consistency_level       = "Session"
    max_interval_in_seconds = 5
    max_staleness_prefix    = 100
  }
  geo_locations = [{
    location          = local.location
    failover_priority = 0
    zone_redundant    = false
  }]
  mongo_databases                    = { main = { name = "db-${var.workload}" } }
  backup                             = { type = "Periodic", tier = null }
  local_authentication_disabled      = false
  public_network_access_enabled      = true
  automatic_failover_enabled         = false
  access_key_metadata_writes_enabled = true
  mongo_server_version               = "4.2"
  enable_telemetry                   = false
}



resource "azurerm_cosmosdb_mongo_collection" "main" {
  name                = "col-items"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
  database_name       = one(keys(module.cosmos_main.mongo_databases))

  index {
    keys   = ["_id"]
    unique = true
  }
}
