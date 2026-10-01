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
  location = "westus2"
  tags     = local.tags
}

resource "azurerm_postgresql_flexible_server" "primary" {
  name                   = "pg-primary-${local.environment}"
  resource_group_name    = azurerm_resource_group.primary.name
  location               = azurerm_resource_group.primary.location
  version                = "14"
  administrator_login    = "pgadmin"
  administrator_password = var.admin_password
  storage_mb             = 32768
  sku_name               = "GP_Standard_D2s_v3"
  zone                   = "1"
  tags                   = local.tags

  backup_retention_days        = 7
  geo_redundant_backup_enabled = true
}