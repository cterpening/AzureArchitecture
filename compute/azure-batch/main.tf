terraform {
  required_version = ">= 1.3.0"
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

resource "azurerm_resource_group" "this" {
  name     = "rg-batch-${var.environment}"
  location = var.location
  tags     = local.tags
}

variable "location" {
  type    = string
  default = "eastus2"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "owner" {
  type    = string
  default = "compute-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-COMPUTE-001"
}

locals {
  storage_name = "stbatch${var.environment}${substr(md5(var.environment), 0, 6)}"
  tags = {
    Environment        = var.environment
    Workload           = "batch"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_storage_account" "this" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_batch_account" "this" {
  name                                = "batch${var.environment}"
  resource_group_name                 = azurerm_resource_group.this.name
  location                            = azurerm_resource_group.this.location
  pool_allocation_mode                = "BatchService"
  storage_account_id                  = azurerm_storage_account.this.id
  storage_account_authentication_mode = "StorageKeys"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "batch_account_id" {
  value = azurerm_batch_account.this.id
}
output "batch_account_endpoint" {
  value = azurerm_batch_account.this.account_endpoint
}
output "batch_principal_id" {
  value = azurerm_batch_account.this.identity[0].principal_id
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-batch"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-batch"
  target_resource_id         = azurerm_batch_account.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

