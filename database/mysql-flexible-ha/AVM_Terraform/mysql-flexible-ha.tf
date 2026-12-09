# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "mysql_main" {
  source  = "Azure/avm-res-dbformysql-flexibleserver/azurerm"
  version = "0.1.9"

  name                = "mysql-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  mysql_version       = "8.0.21"
  high_availability = {
    mode                      = "ZoneRedundant"
    standby_availability_zone = "2"
  }
  maintenance_window           = null
  geo_redundant_backup_enabled = true
  public_network_access        = "Enabled"
  administrator_login          = "mysqladmin"
  administrator_password       = var.admin_password
  backup_retention_days        = 7
  sku_name                     = "GP_Standard_D2ds_v4"
  zone                         = "1"
  enable_telemetry             = false
}
