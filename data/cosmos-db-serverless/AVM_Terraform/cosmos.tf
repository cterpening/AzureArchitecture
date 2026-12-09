module "cosmos_main" {
  source  = "Azure/avm-res-documentdb-databaseaccount/azurerm"
  version = "0.13.0"

  name                = local.account_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
  capabilities = [{
    name = "EnableServerless"
  }]
  backup = {
    type = "Periodic"
  }
  consistency_policy = {
    consistency_level = "Session"
  }
  geo_locations = [{
    location          = azurerm_resource_group.main.location
    failover_priority = 0
    zone_redundant    = false
  }]
  local_authentication_disabled      = false
  access_key_metadata_writes_enabled = true
  public_network_access_enabled      = true
  automatic_failover_enabled         = false
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_cosmosdb_sql_database" "main" {
  name                = local.database_name
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
}

resource "azurerm_cosmosdb_sql_container" "items" {
  name                = local.container_name
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths = ["/id"]
  default_ttl         = -1

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }
}
