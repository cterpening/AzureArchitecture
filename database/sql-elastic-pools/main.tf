terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

# ---------------------------------------------------------------------------
# Log Analytics
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Azure SQL Server
# ---------------------------------------------------------------------------

resource "azurerm_mssql_server" "main" {
  name                         = "sql-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_login
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
  tags                         = local.common_tags

  identity {
    type = "SystemAssigned"
  }

  azuread_administrator {
    login_username = "aad-admin"
    object_id      = data.azurerm_client_config.current.object_id
  }
}

resource "azurerm_mssql_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# ---------------------------------------------------------------------------
# Elastic Pool — shared DTU resources
# ---------------------------------------------------------------------------

resource "azurerm_mssql_elasticpool" "main" {
  name                = "ep-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  server_name         = azurerm_mssql_server.main.name
  license_type        = "LicenseIncluded"
  max_size_gb         = var.pool_max_size_gb
  tags                = local.common_tags

  sku {
    name     = var.pool_sku_name
    tier     = var.pool_sku_tier
    capacity = var.pool_capacity_dtu
    family   = var.pool_sku_family
  }

  per_database_settings {
    min_capacity = var.db_min_dtu
    max_capacity = var.db_max_dtu
  }
}

# ---------------------------------------------------------------------------
# Databases in the elastic pool
# ---------------------------------------------------------------------------

resource "azurerm_mssql_database" "tenant_a" {
  name            = "sqldb-${var.project_name}-tenant-a"
  server_id       = azurerm_mssql_server.main.id
  elastic_pool_id = azurerm_mssql_elasticpool.main.id
  sku_name        = "ElasticPool"
  tags            = merge(local.common_tags, { Tenant = "A" })
}

resource "azurerm_mssql_database" "tenant_b" {
  name            = "sqldb-${var.project_name}-tenant-b"
  server_id       = azurerm_mssql_server.main.id
  elastic_pool_id = azurerm_mssql_elasticpool.main.id
  sku_name        = "ElasticPool"
  tags            = merge(local.common_tags, { Tenant = "B" })
}

resource "azurerm_mssql_database" "tenant_c" {
  name            = "sqldb-${var.project_name}-tenant-c"
  server_id       = azurerm_mssql_server.main.id
  elastic_pool_id = azurerm_mssql_elasticpool.main.id
  sku_name        = "ElasticPool"
  tags            = merge(local.common_tags, { Tenant = "C" })
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "sql_server_diag" {
  name                       = "diag-sql-${local.resource_suffix}"
  target_resource_id         = "${azurerm_mssql_server.main.id}/databases/master"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "SQLSecurityAuditEvents"
  }

  metric {
    category = "Basic"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Data-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "sql_admin_login" {
  type    = string
  default = "sqladminuser"
}

variable "sql_admin_password" {
  type      = string
  sensitive = true
  default   = "P@ssw0rd1234!"
}

variable "pool_sku_name" {
  type    = string
  default = "StandardPool"
}

variable "pool_sku_tier" {
  type    = string
  default = "Standard"
}

variable "pool_sku_family" {
  type    = string
  default = null
}

variable "pool_capacity_dtu" {
  type    = number
  default = 100
}

variable "pool_max_size_gb" {
  type    = number
  default = 100
}

variable "db_min_dtu" {
  type    = number
  default = 0
}

variable "db_max_dtu" {
  type    = number
  default = 50
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "sql_server_fqdn" {
  value = azurerm_mssql_server.main.fully_qualified_domain_name
}

output "elastic_pool_id" {
  value = azurerm_mssql_elasticpool.main.id
}

output "database_tenant_a_id" {
  value = azurerm_mssql_database.tenant_a.id
}

output "database_tenant_b_id" {
  value = azurerm_mssql_database.tenant_b.id
}

output "database_tenant_c_id" {
  value = azurerm_mssql_database.tenant_c.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
