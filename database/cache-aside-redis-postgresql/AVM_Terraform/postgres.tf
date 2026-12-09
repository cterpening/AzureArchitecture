variable "pg_admin_object_id" {
  type        = string
  description = "Object ID of the Entra group that bootstraps PostgreSQL."
  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.pg_admin_object_id))
    error_message = "Supply an Entra group object ID in UUID format."
  }
}
variable "pg_admin_group_name" { type = string }
module "pg_source" {
  source  = "Azure/avm-res-dbforpostgresql-flexibleserver/azurerm"
  version = "0.3.0"

  name                = "${var.prefix}-pg"
  location            = var.location
  tags                = local.tags
  resource_group_name = local.rg
  server_version      = "17"
  authentication = {
    active_directory_auth_enabled = true
    password_auth_enabled         = false
    tenant_id                     = data.azurerm_client_config.current.tenant_id
  }
  maintenance_window = null
  high_availability = var.enable_high_availability ? {
    mode = "ZoneRedundant"
  } : null
  public_network_access_enabled = false
  backup_retention_days         = 7
  sku_name                      = "GP_Standard_D2ds_v5"
  storage_mb                    = 32768
  enable_telemetry              = false
}
resource "azurerm_postgresql_flexible_server_database" "catalog" {
  name      = "catalog"
  server_id = module.pg_source.resource_id
  charset   = "UTF8"
  collation = "en_US.utf8"
}
resource "azurerm_postgresql_flexible_server_active_directory_administrator" "bootstrap" {
  server_name         = module.pg_source.name
  resource_group_name = local.rg
  tenant_id           = data.azurerm_client_config.current.tenant_id
  object_id           = var.pg_admin_object_id
  principal_name      = var.pg_admin_group_name
  principal_type      = "Group"
}
