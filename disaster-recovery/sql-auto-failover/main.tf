terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "location_secondary" {
  type    = string
  default = "westus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "sql-dr"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

variable "sql_admin_password" {
  type      = string
  sensitive = true
  default   = "P@ssw0rd1234!"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}

# Primary region resource group
resource "azurerm_resource_group" "primary" {
  name     = "rg-${var.workload}-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

# Secondary region resource group
resource "azurerm_resource_group" "secondary" {
  name     = "rg-${var.workload}-secondary-${var.environment}"
  location = var.location_secondary
  tags     = local.tags
}

# Log Analytics
resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# Primary SQL Server
resource "azurerm_mssql_server" "primary" {
  name                         = "sql-${var.workload}-primary-${var.environment}"
  resource_group_name          = azurerm_resource_group.primary.name
  location                     = azurerm_resource_group.primary.location
  version                      = "12.0"
  administrator_login          = "sqladmin"
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_monitor_diagnostic_setting" "sql_primary" {
  name                       = "diag-sql-primary"
  target_resource_id         = azurerm_mssql_server.primary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  metric {
    category = "Basic"
    enabled  = true
  }
}

# Secondary SQL Server
resource "azurerm_mssql_server" "secondary" {
  name                         = "sql-${var.workload}-secondary-${var.environment}"
  resource_group_name          = azurerm_resource_group.secondary.name
  location                     = azurerm_resource_group.secondary.location
  version                      = "12.0"
  administrator_login          = "sqladmin"
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.tags

  identity {
    type = "SystemAssigned"
  }
}

# Primary database
resource "azurerm_mssql_database" "this" {
  name         = "db-${var.workload}"
  server_id    = azurerm_mssql_server.primary.id
  collation    = "SQL_Latin1_General_CP1_CI_AS"
  license_type = "LicenseIncluded"
  sku_name     = "GP_Gen5_2"
  tags         = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "db" {
  name                       = "diag-db"
  target_resource_id         = azurerm_mssql_database.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "SQLInsights"
  }

  enabled_log {
    category = "AutomaticTuning"
  }

  metric {
    category = "Basic"
    enabled  = true
  }
}

# Auto-failover group
resource "azurerm_mssql_failover_group" "this" {
  name      = "fog-${var.workload}-${var.environment}"
  server_id = azurerm_mssql_server.primary.id
  databases = [azurerm_mssql_database.this.id]
  tags      = local.tags

  partner_server {
    id = azurerm_mssql_server.secondary.id
  }

  read_write_endpoint_failover_policy {
    mode          = "Automatic"
    grace_minutes = 60
  }
}

output "failover_group_id" {
  value = azurerm_mssql_failover_group.this.id
}

output "primary_server_fqdn" {
  value = azurerm_mssql_server.primary.fully_qualified_domain_name
}

output "secondary_server_fqdn" {
  value = azurerm_mssql_server.secondary.fully_qualified_domain_name
}
