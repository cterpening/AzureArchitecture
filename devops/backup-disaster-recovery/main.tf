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
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
    recovery_services_vaults {
      recover_soft_deleted_backup_protected_vm = true
    }
  }
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  # Primary region resources
  vault_primary_name = "rsv-${var.project_name}-primary-${local.resource_suffix}"
  log_analytics_name = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  # DR resources in secondary region
  vault_dr_name     = "rsv-${var.project_name}-dr-${local.resource_suffix}"
  dr_rg_name        = "rg-${var.project_name}-dr-${local.resource_suffix}"
  vnet_primary_name = "vnet-${var.project_name}-primary-${local.resource_suffix}"
  vnet_dr_name      = "vnet-${var.project_name}-dr-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "dr_location" {
  type        = string
  default     = "westus"
  description = "Secondary Azure region for DR"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "owner" {
  type    = string
  default = "Ops-Team"
}

variable "cost_center" {
  type    = string
  default = "Operations"
}

variable "log_retention_days" {
  type    = number
  default = 90
}

variable "backup_retention_days" {
  type        = number
  default     = 30
  description = "Daily backup retention in days"
}

variable "backup_weekly_count" {
  type        = number
  default     = 12
  description = "Weekly backup retention count"
}

variable "backup_monthly_count" {
  type        = number
  default     = 12
  description = "Monthly backup retention count"
}

# Primary Resource Group
resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# DR Resource Group (secondary region)
resource "azurerm_resource_group" "dr" {
  name     = local.dr_rg_name
  location = var.dr_location
  tags     = merge(local.common_tags, { Role = "DisasterRecovery" })
}

# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Primary Recovery Services Vault
resource "azurerm_recovery_services_vault" "primary" {
  name                = local.vault_primary_name
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  sku                 = "Standard"
  soft_delete_enabled = true
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

# DR Recovery Services Vault (secondary region)
resource "azurerm_recovery_services_vault" "dr" {
  name                = local.vault_dr_name
  resource_group_name = azurerm_resource_group.dr.name
  location            = azurerm_resource_group.dr.location
  sku                 = "Standard"
  soft_delete_enabled = true
  tags                = merge(local.common_tags, { Role = "DisasterRecovery" })

  identity {
    type = "SystemAssigned"
  }
}

# VM Backup Policy (daily backups with weekly and monthly retention)
resource "azurerm_backup_policy_vm" "daily" {
  name                = "bp-vm-daily-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.primary.name
  recovery_vault_name = azurerm_recovery_services_vault.primary.name

  backup {
    frequency = "Daily"
    time      = "23:00"
  }

  retention_daily {
    count = var.backup_retention_days
  }

  retention_weekly {
    count    = var.backup_weekly_count
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = var.backup_monthly_count
    weekdays = ["Sunday"]
    weeks    = ["Last"]
  }
}

# Site Recovery fabric — primary region
resource "azurerm_site_recovery_fabric" "primary" {
  name                = "fabric-primary-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.dr.name
  recovery_vault_name = azurerm_recovery_services_vault.dr.name
  location            = var.location
}

# Site Recovery fabric — DR region
resource "azurerm_site_recovery_fabric" "dr" {
  name                = "fabric-dr-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.dr.name
  recovery_vault_name = azurerm_recovery_services_vault.dr.name
  location            = var.dr_location

  depends_on = [azurerm_site_recovery_fabric.primary]
}

# Site Recovery Protection Container — primary
resource "azurerm_site_recovery_protection_container" "primary" {
  name                 = "container-primary-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.dr.name
  recovery_vault_name  = azurerm_recovery_services_vault.dr.name
  recovery_fabric_name = azurerm_site_recovery_fabric.primary.name
}

# Site Recovery Protection Container — DR
resource "azurerm_site_recovery_protection_container" "dr" {
  name                 = "container-dr-${local.resource_suffix}"
  resource_group_name  = azurerm_resource_group.dr.name
  recovery_vault_name  = azurerm_recovery_services_vault.dr.name
  recovery_fabric_name = azurerm_site_recovery_fabric.dr.name
}

# Diagnostic settings on primary vault
resource "azurerm_monitor_diagnostic_setting" "vault_primary_diag" {
  name                       = "diag-${local.vault_primary_name}"
  target_resource_id         = azurerm_recovery_services_vault.primary.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AzureBackupReport"
  }

  enabled_log {
    category = "CoreAzureBackup"
  }

  metric {
    category = "Health"
    enabled  = true
  }
}

output "resource_group_primary" {
  value = azurerm_resource_group.primary.name
}

output "resource_group_dr" {
  value = azurerm_resource_group.dr.name
}

output "vault_primary_id" {
  value = azurerm_recovery_services_vault.primary.id
}

output "vault_dr_id" {
  value = azurerm_recovery_services_vault.dr.id
}

output "backup_policy_id" {
  value = azurerm_backup_policy_vm.daily.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
