variable "project_name" {
  description = "Project name used for resource naming."
  type        = string
  default     = "datalake"

  validation {
    condition     = length(var.project_name) >= 3 && length(var.project_name) <= 12
    error_message = "project_name must be between 3 and 12 characters."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "test", "stage", "prod"], var.environment)
    error_message = "environment must be one of: dev, test, stage, prod."
  }
}

variable "location" {
  description = "Azure region for deployment."
  type        = string
  default     = "eastus"
}

variable "storage_replication_type" {
  description = "Replication type for the Data Lake storage account."
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.storage_replication_type)
    error_message = "storage_replication_type must be a supported Azure Storage SKU replication type."
  }
}

variable "container_names" {
  description = "Logical data lake containers to create."
  type        = list(string)
  default     = ["raw", "curated", "consumption", "archive"]
}

variable "log_retention_days" {
  description = "Log Analytics retention in days."
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "enable_key_vault" {
  description = "Deploy an Azure Key Vault for related secret storage."
  type        = bool
  default     = true
}

variable "storage_access_tier" {
  description = "Default access tier for the storage account."
  type        = string
  default     = "Hot"

  validation {
    condition     = contains(["Hot", "Cool"], var.storage_access_tier)
    error_message = "storage_access_tier must be Hot or Cool."
  }
}

variable "assign_current_user_storage_blob_data_owner" {
  description = "Assign the current principal Storage Blob Data Owner on the storage account."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Additional tags to apply to resources."
  type        = map(string)
  default     = {}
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
