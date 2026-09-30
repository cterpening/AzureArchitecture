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

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Cosmos DB for PostgreSQL (Citus) Cluster
# ---------------------------------------------------------------------------

resource "azurerm_cosmosdb_postgresql_cluster" "main" {
  name                            = "citus-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  administrator_login_password    = var.admin_password
  coordinator_storage_quota_in_mb = var.coordinator_storage_mb
  coordinator_vcore_count         = var.coordinator_vcores
  node_count                      = var.node_count
  node_storage_quota_in_mb        = var.node_storage_mb
  node_vcores                     = var.node_vcores
  ha_enabled                      = var.ha_enabled
  preferred_primary_zone          = "1"
  shards_on_coordinator_enabled   = false
  tags                            = local.common_tags
}

# Firewall — allow Azure services
resource "azurerm_cosmosdb_postgresql_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  cluster_id       = azurerm_cosmosdb_postgresql_cluster.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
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

variable "admin_password" {
  type      = string
  sensitive = true
  default   = "P@ssw0rd1234!"
}

variable "coordinator_storage_mb" {
  type    = number
  default = 131072
}

variable "coordinator_vcores" {
  type    = number
  default = 2
}

variable "node_count" {
  type    = number
  default = 2
}

variable "node_storage_mb" {
  type    = number
  default = 131072
}

variable "node_vcores" {
  type    = number
  default = 2
}

variable "ha_enabled" {
  type    = bool
  default = false
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "citus_cluster_id" {
  value = azurerm_cosmosdb_postgresql_cluster.main.id
}

output "citus_coordinator_fqdn" {
  value = azurerm_cosmosdb_postgresql_cluster.main.servers[0].fqdn
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-cosmos-db-postgresql"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-cosmos-db-postgresql"
  target_resource_id         = azurerm_cosmosdb_postgresql_cluster.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

