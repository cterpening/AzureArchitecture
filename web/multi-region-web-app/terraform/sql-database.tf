# Random passwords for SQL admin
resource "random_password" "sql_admin" {
  for_each = local.regions
  length   = 24
  special  = true
}

# Regional SQL Servers
resource "azurerm_mssql_server" "regional" {
  for_each                     = local.regions
  name                         = substr(replace("${var.resource_prefix}-${each.key}-sql-${random_string.suffix.result}", "-", ""), 0, 63)
  resource_group_name          = azurerm_resource_group.main.name
  location                     = each.value.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_username
  administrator_login_password = random_password.sql_admin[each.key].result
  minimum_tls_version          = "1.2"
  tags                         = merge(var.tags, { RegionRole = each.key })

  azuread_administrator {
    login_username = var.sql_aad_admin_login
    object_id      = var.sql_aad_admin_object_id
  }
}

# Regional SQL Databases
resource "azurerm_mssql_database" "regional" {
  for_each       = local.regions
  name           = var.database_name
  server_id      = azurerm_mssql_server.regional[each.key].id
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
  server_id        = azurerm_mssql_server.regional[each.key].id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# Store SQL connection strings in Key Vault
resource "azurerm_key_vault_secret" "sql_connection_string" {
  for_each     = local.regions
  name         = "SqlConnectionString"
  value        = "Server=tcp:${azurerm_mssql_server.regional[each.key].fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.regional[each.key].name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=${random_password.sql_admin[each.key].result};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.regional[each.key].id
  depends_on   = [azurerm_key_vault_access_policy.deployer]
}
