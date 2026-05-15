variable "project_name" {
  description = "Project name used for resource naming (lowercase alphanumeric, max 12 chars)"
  type        = string

  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"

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

variable "tags" {
  description = "Additional tags merged onto every resource (merged with common_tags)"
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

# ---------------------------------------------------------------------------
# TODO: Add architecture-specific variables below this line.
# Follow the same pattern: description, type, default, and validation block.
# ---------------------------------------------------------------------------
