variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)."
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)."
  type        = string
  default     = "CC-000"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostics, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}

variable "project_name" {
  type        = string
  description = "Project name (max 14 chars, lowercase alphanumeric)"
  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 14 characters."
  }
}

variable "resource_suffix" {
  type        = string
  description = "Optional override for resource suffix"
  default     = ""
}

variable "synapse_sql_password" {
  type        = string
  description = "SQL administrator password for Synapse workspace"
  sensitive   = true
  validation {
    condition     = length(var.synapse_sql_password) >= 8
    error_message = "synapse_sql_password must be at least 8 characters."
  }
}
variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
