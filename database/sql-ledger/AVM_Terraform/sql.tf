
resource "azurerm_storage_account" "ledger_digests" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

module "sql_main" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = local.server_name
  location                              = azurerm_resource_group.main.location
  tags                                  = local.tags
  resource_group_name                   = azurerm_resource_group.main.name
  managed_identities                    = { system_assigned = true }
  server_version                        = "12.0"
  generate_administrator_login_password = false
  public_network_access_enabled         = true
  administrator_login                   = var.sql_admin_login
  administrator_login_password          = var.sql_admin_password
  enable_telemetry                      = false
}

resource "azurerm_mssql_database" "main" {
  name      = local.db_name
  server_id = module.sql_main.resource_id
  collation = "SQL_Latin1_General_CP1_CI_AS"
  sku_name  = "GP_Gen5_2"
  tags      = local.tags

  ledger_enabled = true
}

resource "azurerm_mssql_server_microsoft_support_auditing_policy" "main" {
  server_id                  = module.sql_main.resource_id
  blob_storage_endpoint      = azurerm_storage_account.ledger_digests.primary_blob_endpoint
  storage_account_access_key = azurerm_storage_account.ledger_digests.primary_access_key
}
