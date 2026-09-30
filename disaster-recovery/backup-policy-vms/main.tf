terraform {
  required_version = ">= 1.3.0"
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
  name_prefix = "${var.workload}-${var.environment}-${random_string.suffix.result}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

# ---------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# Recovery Services Vault
# ---------------------------------------------------------------------------
resource "azurerm_recovery_services_vault" "main" {
  name                         = "rsv-${local.name_prefix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  sku                          = "Standard"
  soft_delete_enabled          = true
  cross_region_restore_enabled = true
  tags                         = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# VM Backup Policy — daily schedule with tiered retention
# ---------------------------------------------------------------------------
resource "azurerm_backup_policy_vm" "main" {
  name                = "policy-vm-daily-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

  timezone = var.backup_timezone

  backup {
    frequency = "Daily"
    time      = "02:00"
  }

  retention_daily {
    count = var.retention_daily_count
  }

  retention_weekly {
    count    = var.retention_weekly_count
    weekdays = ["Sunday"]
  }

  retention_monthly {
    count    = var.retention_monthly_count
    weekdays = ["Sunday"]
    weeks    = ["First"]
  }
}

# ---------------------------------------------------------------------------
# Enroll VMs in backup policy
# ---------------------------------------------------------------------------
resource "azurerm_backup_protected_vm" "main" {
  for_each = toset(var.vm_ids)

  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  source_vm_id        = each.value
  backup_policy_id    = azurerm_backup_policy_vm.main.id
}

# ---------------------------------------------------------------------------
# Managed Identity + Monitoring
# ---------------------------------------------------------------------------
resource "azurerm_user_assigned_identity" "main" {
  name                = "id-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_monitor_diagnostic_setting" "vault" {
  name                       = "diag-vault"
  target_resource_id         = azurerm_recovery_services_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------
variable "workload" {
  description = "Workload name for resource naming"
  type        = string
  default     = "vm-backup"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus"
}

variable "owner" {
  type    = string
  default = "platform-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "Operations"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "backup_timezone" {
  description = "Timezone for backup schedule (e.g. UTC, Pacific Standard Time)"
  type        = string
  default     = "UTC"
}

variable "retention_daily_count" {
  description = "Number of daily recovery points to retain"
  type        = number
  default     = 7
}

variable "retention_weekly_count" {
  description = "Number of weekly recovery points to retain"
  type        = number
  default     = 4
}

variable "retention_monthly_count" {
  description = "Number of monthly recovery points to retain"
  type        = number
  default     = 12
}

variable "vm_ids" {
  description = "List of VM resource IDs to enroll in the backup policy"
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Additional tags merged onto all resources"
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "recovery_vault_id" {
  value = azurerm_recovery_services_vault.main.id
}

output "recovery_vault_name" {
  value = azurerm_recovery_services_vault.main.name
}

output "backup_policy_id" {
  value = azurerm_backup_policy_vm.main.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
