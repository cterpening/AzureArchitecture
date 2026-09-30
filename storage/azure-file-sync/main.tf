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
  default = "storage-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-STG-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "file-sync"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-filesync-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_storage_account" "this" {
  name                     = "stfilesync${var.environment}"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_share" "this" {
  name                 = "share-sync"
  storage_account_name = azurerm_storage_account.this.name
  quota                = 50
}

resource "azurerm_storage_sync" "this" {
  name                = "storagesync-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_storage_sync_group" "this" {
  name            = "sync-group-main"
  storage_sync_id = azurerm_storage_sync.this.id
}

resource "azurerm_storage_sync_cloud_endpoint" "this" {
  name                  = "cloud-endpoint"
  storage_sync_group_id = azurerm_storage_sync_group.this.id
  file_share_name       = azurerm_storage_share.this.name
  storage_account_id    = azurerm_storage_account.this.id
}

output "storage_sync_id" {
  value = azurerm_storage_sync.this.id
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-file-sync"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-file-sync"
  target_resource_id         = azurerm_storage_sync.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

