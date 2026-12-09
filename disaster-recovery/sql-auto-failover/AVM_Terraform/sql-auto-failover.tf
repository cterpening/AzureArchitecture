# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = local.resource_group_name
  location = var.location_secondary
  tags     = local.tags
}

module "sql_primary" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = "sql-${var.workload}-primary-${var.environment}"
  location                              = azurerm_resource_group.primary.location
  tags                                  = local.tags
  enable_telemetry                      = var.enable_avm_telemetry
  resource_group_name                   = azurerm_resource_group.primary.name
  server_version                        = "12.0"
  administrator_login                   = "sqladmin"
  administrator_login_password          = var.sql_admin_password
  generate_administrator_login_password = false
  public_network_access_enabled         = true
  managed_identities                    = { system_assigned = true }
}

module "sql_secondary" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = "sql-${var.workload}-secondary-${var.environment}"
  location                              = azurerm_resource_group.secondary.location
  tags                                  = local.tags
  enable_telemetry                      = var.enable_avm_telemetry
  resource_group_name                   = azurerm_resource_group.secondary.name
  server_version                        = "12.0"
  administrator_login                   = "sqladmin"
  administrator_login_password          = var.sql_admin_password
  generate_administrator_login_password = false
  public_network_access_enabled         = true
  managed_identities                    = { system_assigned = true }
}

resource "azurerm_mssql_database" "main" {
  name         = "db-${var.workload}"
  server_id    = module.sql_primary.resource_id
  collation    = "SQL_Latin1_General_CP1_CI_AS"
  license_type = "LicenseIncluded"
  sku_name     = "GP_Gen5_2"
  tags         = local.tags
}

resource "azurerm_mssql_failover_group" "main" {
  name      = "fog-${var.workload}-${var.environment}"
  server_id = module.sql_primary.resource_id
  databases = [azurerm_mssql_database.main.id]
  tags      = local.tags

  partner_server {
    id = module.sql_secondary.resource_id
  }

  read_write_endpoint_failover_policy {
    mode          = "Automatic"
    grace_minutes = 60
  }
}
