resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

resource "azurerm_storage_account" "ledger_digests" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_mssql_server" "main" {
  name                         = local.server_name
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_login
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_mssql_database" "main" {
  name      = local.db_name
  server_id = azurerm_mssql_server.main.id
  collation = "SQL_Latin1_General_CP1_CI_AS"
  sku_name  = "GP_Gen5_2"
  tags      = local.tags

  ledger_enabled = true
}

resource "azurerm_mssql_server_microsoft_support_auditing_policy" "main" {
  server_id                  = azurerm_mssql_server.main.id
  blob_storage_endpoint      = azurerm_storage_account.ledger_digests.primary_blob_endpoint
  storage_account_access_key = azurerm_storage_account.ledger_digests.primary_access_key
}
