# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "sql_main" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = "sql-${var.workload}-${var.environment}"
  location                              = azurerm_resource_group.main.location
  tags                                  = local.tags
  resource_group_name                   = azurerm_resource_group.main.name
  managed_identities                    = { system_assigned = true }
  server_version                        = "12.0"
  generate_administrator_login_password = false
  public_network_access_enabled         = true
  administrator_login                   = "sqladmin"
  administrator_login_password          = var.sql_admin_password
  enable_telemetry                      = false
}

resource "azurerm_mssql_database" "hyperscale" {
  name         = "db-hyperscale-${var.environment}"
  server_id    = module.sql_main.resource_id
  collation    = "SQL_Latin1_General_CP1_CI_AS"
  license_type = "LicenseIncluded"
  sku_name     = "HS_Gen5_2"
  tags         = local.tags
}
