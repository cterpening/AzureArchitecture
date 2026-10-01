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
# IoT Hub
# ---------------------------------------------------------------------------

variable "iothub_sku" {
  description = "IoT Hub SKU tier (F1=free/dev, B1=basic, S1=standard/prod)"
  type        = string
  default     = "S1"

  validation {
    condition     = contains(["F1", "B1", "B2", "B3", "S1", "S2", "S3"], var.iothub_sku)
    error_message = "iothub_sku must be one of F1, B1, B2, B3, S1, S2, or S3."
  }
}

variable "iothub_capacity" {
  description = "Number of IoT Hub units (1 S1 unit = 400K messages/day)"
  type        = number
  default     = 1

  validation {
    condition     = var.iothub_capacity >= 1 && var.iothub_capacity <= 200
    error_message = "iothub_capacity must be between 1 and 200."
  }
}

variable "iothub_message_retention_days" {
  description = "Number of days IoT Hub retains device-to-cloud messages (1-7)"
  type        = number
  default     = 1

  validation {
    condition     = var.iothub_message_retention_days >= 1 && var.iothub_message_retention_days <= 7
    error_message = "iothub_message_retention_days must be between 1 and 7."
  }
}

# ---------------------------------------------------------------------------
# Event Hubs
# ---------------------------------------------------------------------------

variable "eventhub_sku" {
  description = "Event Hubs namespace SKU (Basic, Standard, Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.eventhub_sku)
    error_message = "eventhub_sku must be Basic, Standard, or Premium."
  }
}

variable "eventhub_capacity" {
  description = "Number of Event Hubs throughput units (1 TU = 1MB/s in, 2MB/s out)"
  type        = number
  default     = 1

  validation {
    condition     = var.eventhub_capacity >= 1 && var.eventhub_capacity <= 20
    error_message = "eventhub_capacity must be between 1 and 20."
  }
}

variable "eventhub_message_retention_days" {
  description = "Event Hubs message retention in days (1-7 for Standard)"
  type        = number
  default     = 1

  validation {
    condition     = var.eventhub_message_retention_days >= 1 && var.eventhub_message_retention_days <= 7
    error_message = "eventhub_message_retention_days must be between 1 and 7."
  }
}

# ---------------------------------------------------------------------------
# Cosmos DB
# ---------------------------------------------------------------------------

variable "cosmosdb_throughput" {
  description = "Cosmos DB provisioned throughput in RU/s (400-1000000, multiples of 100)"
  type        = number
  default     = 400

  validation {
    condition     = var.cosmosdb_throughput >= 400 && var.cosmosdb_throughput <= 1000000
    error_message = "cosmosdb_throughput must be between 400 and 1000000."
  }
}

variable "cosmosdb_consistency_level" {
  description = "Cosmos DB consistency level"
  type        = string
  default     = "Session"

  validation {
    condition     = contains(["Eventual", "ConsistentPrefix", "Session", "BoundedStaleness", "Strong"], var.cosmosdb_consistency_level)
    error_message = "cosmosdb_consistency_level must be one of Eventual, ConsistentPrefix, Session, BoundedStaleness, or Strong."
  }
}

# ---------------------------------------------------------------------------
# Stream Analytics
# ---------------------------------------------------------------------------

variable "stream_analytics_units" {
  description = "Number of Stream Analytics streaming units (1, 3, 6, 12, ...)"
  type        = number
  default     = 1

  validation {
    condition     = contains([1, 3, 6, 12, 18, 24, 30, 36, 42, 48], var.stream_analytics_units)
    error_message = "stream_analytics_units must be a supported value: 1, 3, 6, 12, 18, 24, 30, 36, 42, or 48."
  }
}

# ---------------------------------------------------------------------------
# Azure Functions
# ---------------------------------------------------------------------------

variable "functions_sku" {
  description = "App Service Plan SKU for Azure Functions (Y1=consumption, EP1=elastic premium)"
  type        = string
  default     = "Y1"

  validation {
    condition     = contains(["Y1", "EP1", "EP2", "EP3"], var.functions_sku)
    error_message = "functions_sku must be Y1 (consumption) or EP1/EP2/EP3 (elastic premium)."
  }
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
