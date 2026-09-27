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
  description = "Primary Azure region"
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
  default     = "Data"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
}

variable "consistency_level" {
  description = "Cosmos DB consistency level"
  type        = string
  default     = "Session"
  validation {
    condition     = contains(["Eventual", "ConsistentPrefix", "Session", "BoundedStaleness", "Strong"], var.consistency_level)
    error_message = "Must be a valid Cosmos DB consistency level."
  }
}

variable "failover_locations" {
  description = "Additional geo-failover regions (besides primary)"
  type = list(object({
    location          = string
    failover_priority = number
    zone_redundant    = bool
  }))
  default = [
    {
      location          = "westus"
      failover_priority = 1
      zone_redundant    = false
    }
  ]
}

variable "enable_multi_write" {
  description = "Enable multi-region writes"
  type        = bool
  default     = true
}

variable "enable_serverless" {
  description = "Use serverless capacity mode instead of provisioned"
  type        = bool
  default     = false
}

variable "default_throughput" {
  description = "Container default throughput (RU/s) — ignored when serverless"
  type        = number
  default     = 400
}

variable "databases" {
  description = "Map of databases and their containers to create"
  type = map(object({
    containers = map(object({
      partition_key = string
      throughput    = optional(number)
    }))
  }))
  default = {
    app-db = {
      containers = {
        items = {
          partition_key = "/id"
          throughput    = null
        }
        sessions = {
          partition_key = "/userId"
          throughput    = null
        }
      }
    }
  }
}
