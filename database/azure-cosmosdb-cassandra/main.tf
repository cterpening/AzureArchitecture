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
  default = "CC-DB-002"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "cosmosdb-cassandra"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-cosmos-cassandra-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_cosmosdb_account" "this" {
  name                = "cosmos-cassandra-${var.environment}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  tags                = local.tags

  capabilities {
    name = "EnableCassandra"
  }

  consistency_policy {
    consistency_level       = "BoundedStaleness"
    max_interval_in_seconds = 300
    max_staleness_prefix    = 100000
  }

  geo_location {
    location          = azurerm_resource_group.this.location
    failover_priority = 0
  }

  geo_location {
    location          = "westus2"
    failover_priority = 1
  }
}

resource "azurerm_cosmosdb_cassandra_keyspace" "this" {
  name                = "ks${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  account_name        = azurerm_cosmosdb_account.this.name
  throughput          = 400
}

output "cosmos_endpoint" {
  value = azurerm_cosmosdb_account.this.endpoint
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-cosmosdb-cassandra"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-cosmosdb-cassandra"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-cosmosdb-cassandra"
  target_resource_id         = azurerm_cosmosdb_account.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

