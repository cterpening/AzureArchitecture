variable "project_name" {
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional resource name suffix"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner tag"
  type        = string
  default     = "Data-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Analytics"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
}

variable "synapse_admin_login" {
  description = "Synapse SQL admin login"
  type        = string
  default     = "sqladmin"
}

variable "synapse_admin_password" {
  description = "Synapse SQL admin password"
  type        = string
  sensitive   = true
  default     = "ChangeMe123!"
}

variable "storage_replication" {
  description = "ADLS Gen2 replication type"
  type        = string
  default     = "LRS"
  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "GZRS"], var.storage_replication)
    error_message = "Must be LRS, ZRS, GRS, or GZRS."
  }
}

variable "enable_dedicated_sql_pool" {
  description = "Deploy a dedicated SQL pool (significant cost)"
  type        = bool
  default     = false
}

variable "dedicated_sql_pool_sku" {
  description = "Dedicated SQL pool DWU (e.g., DW100c)"
  type        = string
  default     = "DW100c"
}
