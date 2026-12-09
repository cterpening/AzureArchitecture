# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_storage_data_lake_gen2_filesystem" "main" {
  name               = "synapse-fs"
  storage_account_id = azurerm_storage_account.main.id
}

module "cosmos_main" {
  source  = "Azure/avm-res-documentdb-databaseaccount/azurerm"
  version = "0.13.0"

  name                       = "cosmos-${var.project_name}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  analytical_storage_enabled = true
  tags                       = local.common_tags
  backup = {
    type = "Periodic"
  }
  consistency_policy = {
    consistency_level = "Session"
  }
  analytical_storage_config = {
    schema_type = "WellDefined"
  }
  geo_locations = [{
    location          = local.location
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
  name                = "analyticsdb"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
}

resource "azurerm_cosmosdb_sql_container" "telemetry" {
  name                = "telemetry"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths = ["/deviceId"]
  throughput          = 400

  analytical_storage_ttl = -1
}

module "synapse_main" {
  source  = "Azure/avm-res-synapse-workspace/azurerm"
  version = "0.2.0"

  name                                 = "syn-${var.project_name}-${local.resource_suffix}"
  resource_group_name                  = azurerm_resource_group.main.name
  location                             = azurerm_resource_group.main.location
  storage_data_lake_gen2_filesystem_id = azurerm_storage_data_lake_gen2_filesystem.main.id
  sql_administrator_login              = "sqladmin"
  sql_administrator_login_password     = var.synapse_sql_password
  managed_virtual_network_enabled      = true
  tags                                 = local.common_tags
  managed_identities                   = { system_assigned = true }
  enable_telemetry                     = var.enable_avm_telemetry
}
