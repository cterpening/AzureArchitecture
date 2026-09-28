terraform {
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
  resource_suffix = random_string.suffix.result
  common_tags = {
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_recovery_services_vault" "main" {
  name                         = "rsv-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  sku                          = "Standard"
  soft_delete_enabled          = true
  immutability                 = var.immutability_state
  storage_mode_type            = "GeoRedundant"
  cross_region_restore_enabled = true

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_backup_policy_vm" "main" {
  name                = "bkp-pol-vm-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

  backup {
    frequency = "Daily"
    time      = "02:00"
  }

  retention_daily {
    count = 30
  }

  retention_weekly {
    count    = 12
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = 12
    weeks    = ["First"]
    weekdays = ["Sunday"]
  }
}

resource "azurerm_backup_policy_file_share" "main" {
  name                = "bkp-pol-fs-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

  backup {
    frequency = "Daily"
    time      = "02:00"
  }

  retention_daily {
    count = 30
  }
}

resource "azurerm_monitor_diagnostic_setting" "vault" {
  name                       = "diag-rsv-${local.resource_suffix}"
  target_resource_id         = azurerm_recovery_services_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AzureBackupReport"
    retention_policy {
      enabled = true
      days    = var.log_retention_days
    }
  }

  enabled_log {
    category = "CoreAzureBackup"
    retention_policy {
      enabled = true
      days    = var.log_retention_days
    }
  }

  enabled_log {
    category = "AddonAzureBackupJobs"
    retention_policy {
      enabled = true
      days    = var.log_retention_days
    }
  }

  metric {
    category = "AllMetrics"
    enabled  = true
    retention_policy {
      enabled = true
      days    = var.log_retention_days
    }
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type        = string
  description = "Project name (max 14 chars, lowercase alphanumeric)"
  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 14 characters."
  }
}

variable "environment" {
  type        = string
  description = "Deployment environment (e.g. dev, staging, prod)"
}

variable "location" {
  type        = string
  description = "Azure region"
}

variable "resource_suffix" {
  type        = string
  description = "Optional override for resource suffix"
  default     = ""
}

variable "immutability_state" {
  type        = string
  description = "Vault immutability state: Disabled, Unlocked, or Locked"
  default     = "Disabled"
}

variable "log_retention_days" {
  type        = number
  description = "Log Analytics retention in days"
  default     = 90
}

variable "owner" {
  type        = string
  description = "Workload owner tag value"
}

variable "cost_center" {
  type        = string
  description = "Cost center tag value"
}

variable "tags" {
  type        = map(string)
  description = "Additional tags to merge with common_tags"
  default     = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "recovery_vault_id" {
  description = "Resource ID of the Recovery Services vault"
  value       = azurerm_recovery_services_vault.main.id
}

output "recovery_vault_name" {
  description = "Name of the Recovery Services vault"
  value       = azurerm_recovery_services_vault.main.name
}

output "vm_backup_policy_id" {
  description = "Resource ID of the VM backup policy"
  value       = azurerm_backup_policy_vm.main.id
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}
