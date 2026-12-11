terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

locals {
  tags = merge({
    Owner              = "database-team"
    CostCenter         = "unassigned"
    DataClassification = "Confidential"
    }, var.tags, {
    Environment  = var.environment
    Workload     = var.workload_name
    ManagedBy    = "Terraform"
    CAFCompliant = "true"
  })
  audit_to_monitor = var.enable_auditing && var.enable_diagnostics && var.log_analytics_workspace_id != null
  audit_to_storage = var.enable_auditing && var.audit_storage != null
}

resource "azurerm_mssql_server" "main" {
  name                                    = var.sql_server_name
  resource_group_name                     = var.resource_group_name
  location                                = var.location
  version                                 = "12.0"
  minimum_tls_version                     = "1.2"
  administrator_login                     = var.sql_admin_username
  administrator_login_password_wo         = var.sql_admin_password
  administrator_login_password_wo_version = var.sql_admin_password_version
  public_network_access_enabled           = !var.enable_private_endpoint
  tags                                    = local.tags

  azuread_administrator {
    login_username              = var.sql_aad_admin_login
    object_id                   = var.sql_aad_admin_object_id
    azuread_authentication_only = false
  }
  identity { type = "SystemAssigned" }
}

resource "azurerm_mssql_database" "main" {
  name                                = var.database_name
  server_id                           = azurerm_mssql_server.main.id
  sku_name                            = var.database_sku
  collation                           = "SQL_Latin1_General_CP1_CI_AS"
  max_size_gb                         = var.database_max_size_gb
  zone_redundant                      = var.enable_zone_redundancy
  transparent_data_encryption_enabled = true
  tags                                = local.tags

  short_term_retention_policy {
    retention_days           = var.database_sku == "Basic" ? 7 : var.backup_retention_days
    backup_interval_in_hours = 24
  }
  dynamic "long_term_retention_policy" {
    for_each = var.enable_long_term_retention && var.environment == "prod" ? [1] : []
    content {
      weekly_retention  = "P4W"
      monthly_retention = "P12M"
      yearly_retention  = "P7Y"
      week_of_year      = 1
    }
  }
}

resource "azurerm_mssql_firewall_rule" "azure_services" {
  count            = var.enable_private_endpoint ? 0 : 1
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}
