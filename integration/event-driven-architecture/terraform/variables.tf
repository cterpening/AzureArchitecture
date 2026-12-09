variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "eventdriven"

  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Project name must be lowercase alphanumeric and max 12 characters."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional suffix for resource names. If empty, a random suffix will be generated"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional tags to apply to resources"
  type        = map(string)
  default     = {}
}

# Storage Configuration
variable "storage_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.storage_replication_type)
    error_message = "Storage replication type must be LRS, GRS, RAGRS, ZRS, GZRS, or RAGZRS."
  }
}

variable "enable_event_archive" {
  description = "Enable event archival to storage account"
  type        = bool
  default     = true
}

# Service Bus Configuration
variable "service_bus_sku" {
  description = "Service Bus namespace SKU (Basic, Standard, Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.service_bus_sku)
    error_message = "Service Bus SKU must be Basic, Standard, or Premium."
  }
}

variable "service_bus_capacity" {
  description = "Service Bus Premium capacity (1, 2, 4, 8, or 16 messaging units)"
  type        = number
  default     = 1

  validation {
    condition     = contains([1, 2, 4, 8, 16], var.service_bus_capacity)
    error_message = "Service Bus capacity must be 1, 2, 4, 8, or 16."
  }
}

# Function App Configuration
variable "function_plan_sku" {
  description = "The dedicated Flex Consumption plan SKU for each worker."
  type        = string
  default     = "FC1"

  validation {
    condition     = var.function_plan_sku == "FC1"
    error_message = "Each Flex app needs its own FC1 plan. Migrate older hosts side by side."
  }
}

variable "configure_archive_subscription" {
  description = "Attach Event Grid after publishing and testing the ArchiveEvent function."
  type        = bool
  default     = false
}

# Logic Apps Configuration
variable "enable_logic_apps" {
  description = "Deploy Logic Apps workflow for event orchestration"
  type        = bool
  default     = true
}

# Monitoring Configuration
variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}
variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
