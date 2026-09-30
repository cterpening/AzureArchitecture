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
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "owner" {
  type    = string
  default = "db-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-DB-003"
}

variable "admin_password" {
  type      = string
  default   = "P@ssw0rd1234!"
  sensitive = true
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "postgresql-geo"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "confidential"
  }
}

resource "azurerm_resource_group" "primary" {
  name     = "rg-pg-primary-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = "rg-pg-secondary-${var.environment}"
  location = "westus2"
  tags     = local.tags
}

resource "azurerm_postgresql_flexible_server" "primary" {
  name                   = "pg-primary-${var.environment}"
  resource_group_name    = azurerm_resource_group.primary.name
  location               = azurerm_resource_group.primary.location
  version                = "14"
  administrator_login    = "pgadmin"
  administrator_password = var.admin_password
  storage_mb             = 32768
  sku_name               = "GP_Standard_D2s_v3"
  zone                   = "1"
  tags                   = local.tags

  backup_retention_days        = 7
  geo_redundant_backup_enabled = true
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-pg-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

output "pg_primary_fqdn" {
  value = azurerm_postgresql_flexible_server.primary.fqdn
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-postgresql-geo-redundant"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-postgresql-geo-redundant"
  target_resource_id         = azurerm_postgresql_flexible_server.primary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

