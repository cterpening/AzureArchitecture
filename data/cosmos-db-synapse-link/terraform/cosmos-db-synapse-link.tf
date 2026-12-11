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
  name                             = "st${var.project_name}${local.resource_suffix}"
  resource_group_name              = azurerm_resource_group.main.name
  location                         = azurerm_resource_group.main.location
  account_tier                     = "Standard"
  account_replication_type         = "LRS"
  is_hns_enabled                   = true
  allow_nested_items_to_be_public  = true
  cross_tenant_replication_enabled = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_storage_data_lake_gen2_filesystem" "main" {
  name               = "synapse-fs"
  storage_account_id = azurerm_storage_account.main.id
}

resource "azurerm_cosmosdb_account" "main" {
  name                = "cosmos-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  analytical_storage_enabled = true

  analytical_storage {
    schema_type = "WellDefined"
  }

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = local.location
    failover_priority = 0
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_cosmosdb_sql_database" "main" {
  name                = "analyticsdb"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
}

resource "azurerm_cosmosdb_sql_container" "telemetry" {
  name                = "telemetry"
  resource_group_name = azurerm_resource_group.main.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_paths = ["/deviceId"]
  partition_key_kind  = "Hash"
  throughput          = 400

  analytical_storage_ttl = -1
}

resource "azurerm_synapse_workspace" "main" {
  name                                 = "syn-${var.project_name}-${local.resource_suffix}"
  resource_group_name                  = azurerm_resource_group.main.name
  location                             = azurerm_resource_group.main.location
  storage_data_lake_gen2_filesystem_id = azurerm_storage_data_lake_gen2_filesystem.main.id
  sql_administrator_login              = "sqladmin"
  sql_administrator_login_password     = var.synapse_sql_password
  managed_virtual_network_enabled      = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}