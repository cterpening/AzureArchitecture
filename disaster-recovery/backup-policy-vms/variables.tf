variable "project_name" {
  description = "Project name used for resource naming (lowercase alphanumeric, max 12 chars)"
  type        = string
  default     = "backupvms"

  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional suffix for resource names. A random 6-char suffix is used when empty."
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days"
  type        = number
  default     = 90

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "vault_sku" {
  description = "Recovery Services Vault SKU (Standard or RS0)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "RS0"], var.vault_sku)
    error_message = "vault_sku must be Standard or RS0."
  }
}

variable "cross_region_restore_enabled" {
  description = "Enable cross-region restore on the Recovery Services Vault (requires GRS storage)"
  type        = bool
  default     = true
}

variable "instant_restore_days" {
  description = "Number of days to retain instant recovery snapshots (1–5)"
  type        = number
  default     = 2

  validation {
    condition     = var.instant_restore_days >= 1 && var.instant_restore_days <= 5
    error_message = "instant_restore_days must be between 1 and 5."
  }
}

variable "retention_daily_count" {
  description = "Number of daily recovery points to retain"
  type        = number
  default     = 7

  validation {
    condition     = var.retention_daily_count >= 1 && var.retention_daily_count <= 9999
    error_message = "retention_daily_count must be between 1 and 9999."
  }
}

variable "retention_weekly_count" {
  description = "Number of weekly recovery points to retain"
  type        = number
  default     = 4

  validation {
    condition     = var.retention_weekly_count >= 1 && var.retention_weekly_count <= 5163
    error_message = "retention_weekly_count must be between 1 and 5163."
  }
}

variable "retention_monthly_count" {
  description = "Number of monthly recovery points to retain"
  type        = number
  default     = 12

  validation {
    condition     = var.retention_monthly_count >= 1 && var.retention_monthly_count <= 1188
    error_message = "retention_monthly_count must be between 1 and 1188."
  }
}

variable "vm_ids" {
  description = "List of Azure VM resource IDs to enrol in the backup policy. May be empty for a policy-only deployment."
  type        = list(string)
  default     = []
}

variable "owner" {
  description = "Team or individual responsible for this workload (used in CAF Owner tag)"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code applied to every resource tag"
  type        = string
  default     = "Engineering"
}

variable "data_classification" {
  description = "Data classification applied to every resource tag (Internal, Confidential, Public)"
  type        = string
  default     = "Internal"
}

variable "tags" {
  description = "Additional tags merged onto every resource (merged with common_tags)"
  type        = map(string)
  default     = {}
}

variable "enable_monitoring" {
  description = "Enable monitoring resources (Log Analytics, UAMI, diagnostic settings)"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30
}
