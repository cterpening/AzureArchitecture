# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = format("%s-secondary", local.resource_group_name)
  location = "westus2"
  tags     = local.tags
}

module "pg_primary" {
  source  = "Azure/avm-res-dbforpostgresql-flexibleserver/azurerm"
  version = "0.3.0"

  name                          = "pg-primary-${var.environment}"
  location                      = azurerm_resource_group.primary.location
  tags                          = local.tags
  resource_group_name           = azurerm_resource_group.primary.name
  server_version                = "14"
  maintenance_window            = null
  high_availability             = null
  public_network_access_enabled = true
  administrator_login           = "pgadmin"
  administrator_password        = var.admin_password
  backup_retention_days         = 7
  geo_redundant_backup_enabled  = true
  sku_name                      = "GP_Standard_D2s_v3"
  zone                          = "1"
  storage_mb                    = 32768
  enable_telemetry              = false
}
