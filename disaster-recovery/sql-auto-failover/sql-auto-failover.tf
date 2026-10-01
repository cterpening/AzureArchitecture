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

resource "azurerm_mssql_server" "primary" {
  name                         = "sql-${var.workload}-primary-${local.environment}"
  resource_group_name          = azurerm_resource_group.primary.name
  location                     = azurerm_resource_group.primary.location
  version                      = "12.0"
  administrator_login          = "sqladmin"
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_mssql_server" "secondary" {
  name                         = "sql-${var.workload}-secondary-${local.environment}"
  resource_group_name          = azurerm_resource_group.secondary.name
  location                     = azurerm_resource_group.secondary.location
  version                      = "12.0"
  administrator_login          = "sqladmin"
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_mssql_database" "main" {
  name         = "db-${var.workload}"
  server_id    = azurerm_mssql_server.primary.id
  collation    = "SQL_Latin1_General_CP1_CI_AS"
  license_type = "LicenseIncluded"
  sku_name     = "GP_Gen5_2"
  tags         = local.tags
}

resource "azurerm_mssql_failover_group" "main" {
  name      = "fog-${var.workload}-${local.environment}"
  server_id = azurerm_mssql_server.primary.id
  databases = [azurerm_mssql_database.main.id]
  tags      = local.tags

  partner_server {
    id = azurerm_mssql_server.secondary.id
  }

  read_write_endpoint_failover_policy {
    mode          = "Automatic"
    grace_minutes = 60
  }
}