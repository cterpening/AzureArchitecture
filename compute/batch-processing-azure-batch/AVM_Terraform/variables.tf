variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "eastus"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string
  default     = "batch"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# Batch Account Configuration
variable "batch_pool_allocation_mode" {
  description = "Pool allocation mode (BatchService or UserSubscription)"
  type        = string
  default     = "BatchService"

  validation {
    condition     = contains(["BatchService", "UserSubscription"], var.batch_pool_allocation_mode)
    error_message = "Pool allocation mode must be BatchService or UserSubscription."
  }
}

# Batch Pool Configuration
variable "batch_pool_vm_size" {
  description = "VM size for batch pool nodes"
  type        = string
  default     = "Standard_D2s_v3"
}

variable "batch_pool_node_agent_sku" {
  description = "Optional node agent SKU override for the selected pool image. Defaults to the matching Linux or Windows agent."
  type        = string
  default     = null
}

variable "batch_pool_os_type" {
  description = "Operating system type (linux or windows)"
  type        = string
  default     = "linux"

  validation {
    condition     = contains(["linux", "windows"], var.batch_pool_os_type)
    error_message = "OS type must be linux or windows."
  }
}

variable "enable_auto_scale" {
  description = "Enable auto-scaling for the batch pool"
  type        = bool
  default     = true
}

variable "batch_pool_node_count_min" {
  description = "Minimum number of nodes in the pool (for auto-scale)"
  type        = number
  default     = 0

  validation {
    condition     = var.batch_pool_node_count_min >= 0
    error_message = "Minimum node count must be >= 0."
  }
}

variable "batch_pool_node_count_max" {
  description = "Maximum number of nodes in the pool (for auto-scale)"
  type        = number
  default     = 10

  validation {
    condition     = var.batch_pool_node_count_max > 0
    error_message = "Maximum node count must be > 0."
  }
}

variable "batch_pool_fixed_node_count" {
  description = "Fixed number of dedicated nodes (when auto-scale is disabled)"
  type        = number
  default     = 2

  validation {
    condition     = var.batch_pool_fixed_node_count >= 0
    error_message = "Fixed node count must be >= 0."
  }
}

variable "batch_pool_low_priority_node_count" {
  description = "Number of low-priority nodes (cost-effective but can be preempted)"
  type        = number
  default     = 0

  validation {
    condition     = var.batch_pool_low_priority_node_count >= 0
    error_message = "Low-priority node count must be >= 0."
  }
}

variable "auto_scale_evaluation_interval" {
  description = "Auto-scale evaluation interval (e.g., PT5M for 5 minutes)"
  type        = string
  default     = "PT5M"
}

# Storage Configuration
variable "storage_account_tier" {
  description = "Storage account tier (Standard or Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.storage_account_tier)
    error_message = "Storage account tier must be Standard or Premium."
  }
}

variable "storage_account_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.storage_account_replication_type)
    error_message = "Invalid storage replication type."
  }
}

variable "enable_storage_versioning" {
  description = "Enable blob versioning on storage account"
  type        = bool
  default     = true
}

variable "storage_delete_retention_days" {
  description = "Number of days to retain deleted blobs"
  type        = number
  default     = 7

  validation {
    condition     = var.storage_delete_retention_days >= 1 && var.storage_delete_retention_days <= 365
    error_message = "Delete retention days must be between 1 and 365."
  }
}

# Networking Configuration
variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "batch_subnet_prefix" {
  description = "Address prefix for the batch pool subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "enable_vnet_integration" {
  description = "Enable VNet integration for batch pool"
  type        = bool
  default     = true
}

variable "allowed_ip_ranges" {
  description = "List of allowed IP ranges for storage account access"
  type        = list(string)
  default     = []
}

# Container Registry Configuration
variable "enable_container_registry" {
  description = "Enable Azure Container Registry for containerized workloads"
  type        = bool
  default     = false
}

variable "container_registry_sku" {
  description = "SKU for Azure Container Registry"
  type        = string
  default     = "Premium"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.container_registry_sku)
    error_message = "Container Registry SKU must be Basic, Standard, or Premium."
  }
}

# Key Vault Configuration
variable "key_vault_sku" {
  description = "SKU for Key Vault"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku)
    error_message = "Key Vault SKU must be standard or premium."
  }
}

variable "key_vault_soft_delete_retention_days" {
  description = "Number of days to retain soft-deleted Key Vault items"
  type        = number
  default     = 7

  validation {
    condition     = var.key_vault_soft_delete_retention_days >= 7 && var.key_vault_soft_delete_retention_days <= 90
    error_message = "Soft delete retention days must be between 7 and 90."
  }
}

# Monitoring Configuration
variable "log_analytics_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30

  validation {
    condition     = var.log_analytics_retention_days >= 30 && var.log_analytics_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}

variable "enable_diagnostic_settings" {
  description = "Enable diagnostic settings for all resources"
  type        = bool
  default     = true
}

variable "diagnostic_log_categories" {
  description = "List of log categories to enable for diagnostics"
  type        = list(string)
  default = [
    "ServiceLog"
  ]
}

variable "diagnostic_metric_categories" {
  description = "List of metric categories to enable for diagnostics"
  type        = list(string)
  default = [
    "AllMetrics"
  ]
}

# Application Insights Configuration
variable "application_insights_type" {
  description = "Application type for Application Insights"
  type        = string
  default     = "other"

  validation {
    condition     = contains(["web", "other"], var.application_insights_type)
    error_message = "Application Insights type must be web or other."
  }
}

# Start Task Configuration
variable "enable_start_task" {
  description = "Enable start task for pool nodes"
  type        = bool
  default     = true
}

variable "start_task_command" {
  description = "Optional startup command. Linux defaults to installing Python and Windows uses a cmd startup message."
  type        = string
  default     = null
}

variable "start_task_max_retries" {
  description = "Maximum number of retries for start task"
  type        = number
  default     = 3

  validation {
    condition     = var.start_task_max_retries >= 0
    error_message = "Start task max retries must be >= 0."
  }
}
variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
