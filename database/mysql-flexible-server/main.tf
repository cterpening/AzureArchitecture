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
# Log Analytics Workspace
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
# Azure Database for MySQL Flexible Server
# ---------------------------------------------------------------------------

resource "azurerm_mysql_flexible_server" "main" {
  name                         = "mysql-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  administrator_login          = var.admin_username
  administrator_password       = var.admin_password
  sku_name                     = var.sku_name
  version                      = "8.0.21"
  backup_retention_days        = 7
  geo_redundant_backup_enabled = false
  zone                         = "1"
  tags                         = local.common_tags

  dynamic "high_availability" {
    for_each = var.enable_ha ? [1] : []
    content {
      mode = "SameZone"
    }
  }
}

# ---------------------------------------------------------------------------
# MySQL Server Server Configurations
# ---------------------------------------------------------------------------

resource "azurerm_mysql_flexible_server_configuration" "require_secure_transport" {
  name                = "require_secure_transport"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = azurerm_mysql_flexible_server.main.name
  value               = "ON"
}

resource "azurerm_mysql_flexible_server_configuration" "innodb_buffer_pool_size" {
  name                = "innodb_buffer_pool_size"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = azurerm_mysql_flexible_server.main.name
  value               = "134217728"
}

# ---------------------------------------------------------------------------
# MySQL Flexible Database
# ---------------------------------------------------------------------------

resource "azurerm_mysql_flexible_database" "main" {
  name                = "${var.project_name}db"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = azurerm_mysql_flexible_server.main.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}

# ---------------------------------------------------------------------------
# Diagnostic Settings for MySQL Flexible Server
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "mysql" {
  name                       = "diag-mysql-${local.resource_suffix}"
  target_resource_id         = azurerm_mysql_flexible_server.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "MySqlAuditLogs"
  }

  enabled_log {
    category = "MySqlSlowLogs"
  }

  metric {
    category = "AllMetrics"
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  description = "Project name for resource naming (max 14 lowercase alphanumeric)"
  type        = string

  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Project name must be 14 characters or fewer and contain only lowercase letters and numbers."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional resource suffix override; defaults to random string"
  type        = string
  default     = ""
}

variable "admin_username" {
  description = "Administrator login username for MySQL Flexible Server"
  type        = string
  default     = "mysqladmin"
}

variable "admin_password" {
  description = "Administrator login password for MySQL Flexible Server (min 8 chars)"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.admin_password) >= 8
    error_message = "Administrator password must be at least 8 characters long."
  }
}

variable "sku_name" {
  description = "SKU tier and compute size for MySQL Flexible Server"
  type        = string
  default     = "B_Standard_B1ms"
}

variable "enable_ha" {
  description = "Enable High Availability (SameZone) for the MySQL Flexible Server"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Log retention in days for Log Analytics"
  type        = number
  default     = 30
}

variable "owner" {
  description = "Owner tag value"
  type        = string
  default     = "Platform-Team"
}

variable "cost_center" {
  description = "Cost center tag value"
  type        = string
  default     = "Engineering"
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "mysql_server_fqdn" {
  description = "Fully Qualified Domain Name of the MySQL Flexible Server"
  value       = azurerm_mysql_flexible_server.main.fqdn
}

output "database_name" {
  description = "Name of the MySQL Flexible Database"
  value       = azurerm_mysql_flexible_database.main.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-mysql-flexible-server"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

