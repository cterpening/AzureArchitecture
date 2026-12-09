# Random password for SQL admin
resource "random_password" "sql_admin" {
  length  = 24
  special = true
}

# SQL Server
module "sql_main" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = "${var.resource_prefix}-sql-${random_string.suffix.result}"
  location                              = azurerm_resource_group.main.location
  tags                                  = var.tags
  resource_group_name                   = azurerm_resource_group.main.name
  server_version                        = "12.0"
  generate_administrator_login_password = false
  azuread_administrator = {
    login_username = var.sql_aad_admin_login
    object_id      = var.sql_aad_admin_object_id
  }
  public_network_access_enabled = true
  administrator_login           = var.sql_admin_username
  administrator_login_password  = random_password.sql_admin.result
  enable_telemetry              = false
}

# SQL Database
resource "azurerm_mssql_database" "main" {
  name           = var.database_name
  server_id      = module.sql_main.resource_id
  collation      = "SQL_Latin1_General_CP1_CI_AS"
  max_size_gb    = var.database_max_size_gb
  sku_name       = var.database_sku
  zone_redundant = var.database_zone_redundant

  tags = var.tags
}

# SQL Firewall Rule - Allow Azure Services
resource "azurerm_mssql_firewall_rule" "allow_azure_services" {
  name             = "AllowAzureServices"
  server_id        = module.sql_main.resource_id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# Store SQL connection string in Key Vault
resource "azurerm_key_vault_secret" "sql_connection_string" {
  name         = "SqlConnectionString"
  value        = "Server=tcp:${nonsensitive(module.sql_main.resource.fully_qualified_domain_name)},1433;Initial Catalog=${azurerm_mssql_database.main.name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=${random_password.sql_admin.result};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_key_vault_access_policy.deployer]
}
