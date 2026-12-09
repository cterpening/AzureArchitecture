# Random passwords for SQL admin
resource "random_password" "sql_admin" {
  for_each = local.regions
  length   = 24
  special  = true
}

# Regional SQL Servers
module "sql_regional" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  for_each                              = local.regions
  name                                  = substr(replace("${var.resource_prefix}-${each.key}-sql-${random_string.suffix.result}", "-", ""), 0, 63)
  location                              = each.value.location
  tags                                  = merge(var.tags, { RegionRole = each.key })
  resource_group_name                   = azurerm_resource_group.main.name
  server_version                        = "12.0"
  generate_administrator_login_password = false
  azuread_administrator = {
    login_username = var.sql_aad_admin_login
    object_id      = var.sql_aad_admin_object_id
  }
  public_network_access_enabled = true
  administrator_login           = var.sql_admin_username
  administrator_login_password  = random_password.sql_admin[each.key].result
  enable_telemetry              = false
}

# Regional SQL Databases
resource "azurerm_mssql_database" "regional" {
  for_each       = local.regions
  name           = var.database_name
  server_id      = module.sql_regional[each.key].resource_id
  collation      = "SQL_Latin1_General_CP1_CI_AS"
  max_size_gb    = var.database_max_size_gb
  sku_name       = var.database_sku
  zone_redundant = var.database_zone_redundant
  tags           = merge(var.tags, { RegionRole = each.key })
}

# SQL Firewall Rules - Allow Azure Services
resource "azurerm_mssql_firewall_rule" "allow_azure_services" {
  for_each         = local.regions
  name             = "AllowAzureServices"
  server_id        = module.sql_regional[each.key].resource_id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# Store SQL connection strings in Key Vault
resource "azurerm_key_vault_secret" "sql_connection_string" {
  for_each     = local.regions
  name         = "SqlConnectionString"
  value        = "Server=tcp:${nonsensitive(module.sql_regional[each.key].resource.fully_qualified_domain_name)},1433;Initial Catalog=${azurerm_mssql_database.regional[each.key].name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=${random_password.sql_admin[each.key].result};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.regional[each.key].id
  depends_on   = [azurerm_key_vault_access_policy.deployer]
}
