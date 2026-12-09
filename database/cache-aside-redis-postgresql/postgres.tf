variable "pg_admin_object_id" {
  type        = string
  description = "Object ID of the Entra group that bootstraps PostgreSQL."
  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.pg_admin_object_id))
    error_message = "Supply an Entra group object ID in UUID format."
  }
}
variable "pg_admin_group_name" { type = string }
resource "azurerm_postgresql_flexible_server" "source" {
  name                          = "${var.prefix}-pg"
  resource_group_name           = local.rg
  location                      = var.location
  version                       = "17"
  sku_name                      = "GP_Standard_D2ds_v5"
  storage_mb                    = 32768
  backup_retention_days         = 7
  public_network_access_enabled = false
  authentication {
    active_directory_auth_enabled = true
    password_auth_enabled         = false
    tenant_id                     = data.azurerm_client_config.current.tenant_id
  }
  dynamic "high_availability" {
    for_each = var.enable_high_availability ? [1] : []
    content { mode = "ZoneRedundant" }
  }
  tags = local.tags
}
resource "azurerm_postgresql_flexible_server_database" "catalog" {
  name      = "catalog"
  server_id = azurerm_postgresql_flexible_server.source.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}
resource "azurerm_postgresql_flexible_server_active_directory_administrator" "bootstrap" {
  server_name         = azurerm_postgresql_flexible_server.source.name
  resource_group_name = local.rg
  tenant_id           = data.azurerm_client_config.current.tenant_id
  object_id           = var.pg_admin_object_id
  principal_name      = var.pg_admin_group_name
  principal_type      = "Group"
}
