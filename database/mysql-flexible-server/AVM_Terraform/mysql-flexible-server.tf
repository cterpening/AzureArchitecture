# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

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

module "mysql_main" {
  source  = "Azure/avm-res-dbformysql-flexibleserver/azurerm"
  version = "0.1.9"

  name                = "mysql-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
  resource_group_name = azurerm_resource_group.main.name
  mysql_version       = "8.0.21"
  maintenance_window  = null
  high_availability = var.enable_ha ? {
    mode = "SameZone"
  } : null
  geo_redundant_backup_enabled = false
  public_network_access        = "Enabled"
  administrator_login          = var.admin_username
  administrator_password       = var.admin_password
  backup_retention_days        = 7
  sku_name                     = var.sku_name
  zone                         = "1"
  enable_telemetry             = false
}

resource "azurerm_mysql_flexible_server_configuration" "require_secure_transport" {
  name                = "require_secure_transport"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = module.mysql_main.resource_name
  value               = "ON"
}

resource "azurerm_mysql_flexible_server_configuration" "innodb_buffer_pool_size" {
  name                = "innodb_buffer_pool_size"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = module.mysql_main.resource_name
  value               = "134217728"
}

resource "azurerm_mysql_flexible_database" "main" {
  name                = "${var.project_name}db"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = module.mysql_main.resource_name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}
