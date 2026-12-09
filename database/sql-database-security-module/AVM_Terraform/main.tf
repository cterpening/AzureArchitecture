terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "= 0.14.2"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
    modtm = {
      source  = "Azure/modtm"
      version = "= 0.3.5"
    }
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

module "sql_main" {
  source  = "Azure/avm-res-sql-server/azurerm"
  version = "0.3.0"

  name                                  = var.sql_server_name
  location                              = var.location
  tags                                  = local.tags
  resource_group_name                   = var.resource_group_name
  managed_identities                    = { system_assigned = true }
  server_version                        = "12.0"
  generate_administrator_login_password = false
  azuread_administrator = {
    login_username              = var.sql_aad_admin_login
    object_id                   = var.sql_aad_admin_object_id
    azuread_authentication_only = false
  }
  public_network_access_enabled           = !var.enable_private_endpoint
  administrator_login                     = var.sql_admin_username
  administrator_login_password_wo         = var.sql_admin_password
  administrator_login_password_wo_version = var.sql_admin_password_version
  enable_telemetry                        = false
}

resource "azurerm_mssql_database" "main" {
  name                                = var.database_name
  server_id                           = module.sql_main.resource_id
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
  server_id        = module.sql_main.resource_id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}
