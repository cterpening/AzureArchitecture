resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

# ---------------------------------------------------------------------------
# Log Analytics
# ---------------------------------------------------------------------------


# ---------------------------------------------------------------------------
# User-Assigned Managed Identity
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  name                = local.identity_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Key Vault
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  tags                       = local.common_tags

  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }
}

resource "azurerm_role_assignment" "identity_kv" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

# ---------------------------------------------------------------------------
# Azure Cosmos DB Account (multi-region)
# ---------------------------------------------------------------------------

module "cosmos_main" {
  source  = "Azure/avm-res-documentdb-databaseaccount/azurerm"
  version = "0.13.0"

  name                          = local.cosmos_name
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  tags                          = local.common_tags
  public_network_access_enabled = !var.enable_private_endpoints
  backup = {
    type                = "Periodic"
    interval_in_minutes = 240
    retention_in_hours  = 8
    storage_redundancy  = "Geo"
  }
  consistency_policy = {
    consistency_level = var.consistency_level
  }
  geo_locations = concat([{
    location          = azurerm_resource_group.main.location
    failover_priority = 0
    zone_redundant    = var.enable_zone_redundancy
  }], var.failover_locations)
  local_authentication_disabled      = false
  access_key_metadata_writes_enabled = true
  automatic_failover_enabled         = false
  managed_identities = {
    system_assigned            = false
    user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id]
  }
  capabilities                     = var.enable_serverless ? [{ name = "EnableServerless" }] : []
  multiple_write_locations_enabled = var.enable_multi_write
  enable_telemetry                 = var.enable_avm_telemetry
}

resource "azurerm_monitor_diagnostic_setting" "cosmos" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-cosmos-${var.project_name}-${var.environment}"
  target_resource_id         = module.cosmos_main.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "DataPlaneRequests"
  }

  enabled_log {
    category = "QueryRuntimeStatistics"
  }

  enabled_log {
    category = "ControlPlaneRequests"
  }

  enabled_metric {
    category = "Requests"
  }
}

# ---------------------------------------------------------------------------
# Cosmos DB Databases and Containers
# ---------------------------------------------------------------------------

resource "azurerm_cosmosdb_sql_database" "dbs" {
  for_each            = var.databases
  name                = each.key
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
}

resource "azurerm_cosmosdb_sql_container" "containers" {
  for_each = {
    for pair in flatten([
      for db_key, db in var.databases : [
        for c_key, c in db.containers : {
          key           = "${db_key}/${c_key}"
          db_key        = db_key
          container_key = c_key
          partition_key = c.partition_key
          throughput    = c.throughput
        }
      ]
    ]) : pair.key => pair
  }

  name                = each.value.container_key
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
  database_name       = each.value.db_key
  partition_key_paths = [each.value.partition_key]
  throughput          = var.enable_serverless ? null : coalesce(each.value.throughput, var.default_throughput)

  indexing_policy {
    indexing_mode = "consistent"

    included_path {
      path = "/*"
    }
  }

  depends_on = [azurerm_cosmosdb_sql_database.dbs]
}

# ---------------------------------------------------------------------------
# RBAC for identity
# ---------------------------------------------------------------------------

resource "azurerm_cosmosdb_sql_role_assignment" "identity" {
  resource_group_name = azurerm_resource_group.main.name
  account_name        = module.cosmos_main.name
  role_definition_id  = "${module.cosmos_main.resource_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id        = azurerm_user_assigned_identity.main.principal_id
  scope               = module.cosmos_main.resource_id
}

# ---------------------------------------------------------------------------
# Production hardening: Private Endpoint (enable_private_endpoints = true)
# Why: removes Cosmos DB from the public internet; required for regulated workloads.
# Default off so the pattern deploys standalone without a pre-existing VNet.
# ---------------------------------------------------------------------------

resource "azurerm_private_endpoint" "cosmos" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "pe-${local.cosmos_name}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = var.private_endpoint_subnet_id
  tags                = local.common_tags

  private_service_connection {
    name                           = "psc-${local.cosmos_name}"
    private_connection_resource_id = module.cosmos_main.resource_id
    is_manual_connection           = false
    subresource_names              = ["Sql"]
  }
}

# ---------------------------------------------------------------------------
# Production hardening: Budget Alert (enable_budget_alert = true)
# Why: multi-region Cosmos DB writes can spike unexpectedly; 80%/100% alerts
# give early warning before the bill arrives.
# Default off because it requires budget_contact_email input.
# ---------------------------------------------------------------------------

resource "azurerm_consumption_budget_resource_group" "main" {
  count             = var.enable_budget_alert ? 1 : 0
  name              = "budget-${var.project_name}-${var.environment}"
  resource_group_id = azurerm_resource_group.main.id
  amount            = var.budget_amount
  time_grain        = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00'Z'", timestamp())
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = [var.budget_contact_email]
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = [var.budget_contact_email]
  }
}
