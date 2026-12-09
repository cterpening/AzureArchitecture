variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "eventhub-func"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "eastus"
}

variable "resource_group_name" {
  description = "Name of the resource group (optional, will be generated if not provided)"
  type        = string
  default     = ""
}

# Event Hubs Configuration
variable "eventhub_sku" {
  description = "Event Hubs namespace SKU (Basic, Standard, Premium)"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.eventhub_sku)
    error_message = "SKU must be Basic, Standard, or Premium."
  }
}

variable "eventhub_capacity" {
  description = "Event Hubs throughput units (1-20 for Standard, 1-10 for Premium)"
  type        = number
  default     = 2
}

variable "eventhub_partition_count" {
  description = "Number of partitions for the Event Hub (affects parallel processing)"
  type        = number
  default     = 4
  validation {
    condition     = var.eventhub_partition_count >= 2 && var.eventhub_partition_count <= 32
    error_message = "Partition count must be between 2 and 32."
  }
}

variable "eventhub_message_retention" {
  description = "Message retention in days (1-7 for Standard, 1-90 for Premium)"
  type        = number
  default     = 1
}

variable "enable_auto_inflate" {
  description = "Enable auto-inflate for Event Hubs namespace"
  type        = bool
  default     = false
}

variable "maximum_throughput_units" {
  description = "Maximum throughput units when auto-inflate is enabled"
  type        = number
  default     = 10
}

# Function App Configuration
variable "function_app_plan_type" {
  description = "Function App plan type (Premium or Dedicated)"
  type        = string
  default     = "Premium"
  validation {
    condition     = contains(["Premium", "Dedicated"], var.function_app_plan_type)
    error_message = "Use Premium or Dedicated. Linux Consumption does not support current .NET workers."
  }
}

variable "function_app_sku" {
  description = "Function App SKU (EP1, EP2, EP3 for Premium, or an App Service SKU for Dedicated)"
  type        = string
  default     = "EP1"
}

variable "function_app_runtime" {
  description = "Function App runtime stack (dotnet-isolated, node, python, java); dotnet is a legacy alias for isolated"
  type        = string
  default     = "dotnet-isolated"

  validation {
    condition     = contains(["dotnet-isolated", "dotnet", "node", "python", "java"], var.function_app_runtime)
    error_message = "Select dotnet-isolated, node, python or java."
  }
}

variable "function_app_runtime_version" {
  description = "Function App runtime version"
  type        = string
  default     = "10.0"
}

variable "function_app_worker_count" {
  description = "Number of workers for Premium plan"
  type        = number
  default     = 1
}

variable "maximum_elastic_worker_count" {
  description = "Maximum number of workers for elastic scale"
  type        = number
  default     = 10
}

# Storage Configuration
variable "storage_account_tier" {
  description = "Storage account tier (Standard or Premium)"
  type        = string
  default     = "Standard"
}

variable "storage_account_replication_type" {
  description = "Storage account replication type (LRS, GRS, RAGRS, ZRS)"
  type        = string
  default     = "ZRS"
}

# Monitoring Configuration
variable "enable_application_insights" {
  description = "Enable Application Insights for monitoring"
  type        = bool
  default     = true
}

variable "log_analytics_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}

# Security Configuration
variable "enable_managed_identity" {
  description = "Enable system-assigned managed identity"
  type        = bool
  default     = true
}

variable "allowed_ip_ranges" {
  description = "List of allowed IP ranges for Function App"
  type        = list(string)
  default     = []
}

# Tags
variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment        = "Development"
    Workload           = "EventProcessing"
    ManagedBy          = "Terraform"
    Owner              = "Platform-Team"
    CostCenter         = "Engineering"
    DataClassification = "Internal"
  }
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
