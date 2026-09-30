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
  name     = "rg-backupvault-${var.environment}"
  location = var.location
  tags     = local.tags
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
  default = "ops-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "CC-OPS-001"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = "backupvault"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

# Azure Backup Vault (newer API — separate from Recovery Services Vault)
resource "azurerm_data_protection_backup_vault" "this" {
  name                = "bvault-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  datastore_type      = "VaultStore"
  redundancy          = "GeoRedundant"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# Backup policy for Azure Blobs
resource "azurerm_data_protection_backup_policy_blob_storage" "this" {
  name               = "bkpol-blobs-${var.environment}"
  vault_id           = azurerm_data_protection_backup_vault.this.id
  retention_duration = "P30D"
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "backup_vault_id" {
  value = azurerm_data_protection_backup_vault.this.id
}

output "backup_vault_principal_id" {
  value = azurerm_data_protection_backup_vault.this.identity[0].principal_id
}

output "blob_policy_id" {
  value = azurerm_data_protection_backup_policy_blob_storage.this.id
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-backup-vault"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-backup-vault"
  target_resource_id         = azurerm_data_protection_backup_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

