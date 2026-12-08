# Random password for SQL Server admin
resource "random_password" "sql_admin" {
  count = var.enable_sql_output ? 1 : 0

  length           = 24
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
  min_lower        = 1
  min_upper        = 1
  min_numeric      = 1
  min_special      = 1
}

# SQL Server
resource "azurerm_mssql_server" "main" {
  count = var.enable_sql_output ? 1 : 0

  name                         = local.sql_server_name
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = local.sql_admin_login
  administrator_login_password = var.sql_admin_password != null ? var.sql_admin_password : random_password.sql_admin[0].result
  minimum_tls_version          = "1.2"

  azuread_administrator {
    login_username = "AzureAD Admin"
    object_id      = data.azurerm_client_config.current.object_id
  }

  tags = local.common_tags
}

# SQL Database
resource "azurerm_mssql_database" "main" {
  count = var.enable_sql_output ? 1 : 0

  name           = local.sql_database_name
  server_id      = azurerm_mssql_server.main[0].id
  collation      = "SQL_Latin1_General_CP1_CI_AS"
  max_size_gb    = var.sql_database_max_size_gb
  sku_name       = var.sql_database_sku
  zone_redundant = false

  tags = local.common_tags
}

# Firewall Rule - Allow Azure Services
resource "azurerm_mssql_firewall_rule" "azure_services" {
  count = var.enable_sql_output ? 1 : 0

  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.main[0].id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# Firewall Rules - Allowed IP Addresses
resource "azurerm_mssql_firewall_rule" "allowed_ips" {
  for_each = var.enable_sql_output ? toset(var.allowed_ip_addresses) : []

  name             = "AllowIP-${replace(each.value, ".", "-")}"
  server_id        = azurerm_mssql_server.main[0].id
  start_ip_address = each.value
  end_ip_address   = each.value
}

# Diagnostic Settings for SQL Database
resource "azurerm_monitor_diagnostic_setting" "sql_database" {
  count = var.enable_sql_output && (var.enable_monitoring && var.enable_diagnostics) ? 1 : 0

  name                       = "sql-database-diagnostics"
  target_resource_id         = azurerm_mssql_database.main[0].id
  log_analytics_workspace_id = one(azurerm_log_analytics_workspace.main[*].id)

  enabled_log {
    category = "SQLInsights"
  }

  enabled_log {
    category = "AutomaticTuning"
  }

  enabled_log {
    category = "QueryStoreRuntimeStatistics"
  }

  enabled_log {
    category = "QueryStoreWaitStatistics"
  }

  enabled_log {
    category = "Errors"
  }

  enabled_log {
    category = "DatabaseWaitStatistics"
  }

  enabled_log {
    category = "Timeouts"
  }

  enabled_log {
    category = "Blocks"
  }

  enabled_log {
    category = "Deadlocks"
  }

  metric {
    category = "Basic"
    enabled  = true
  }

  metric {
    category = "InstanceAndAppAdvanced"
    enabled  = true
  }

  metric {
    category = "WorkloadManagement"
    enabled  = true
  }
}

# Data source for current client config
data "azurerm_client_config" "current" {}