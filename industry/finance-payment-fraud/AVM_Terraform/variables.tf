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
  description = "Project name (max 14 chars, lowercase alphanumeric)."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{1,14}$", var.project_name))
    error_message = "project_name must be 1-14 lowercase alphanumeric characters."
  }
}

variable "resource_suffix" {
  description = "Optional resource suffix override."
  type        = string
  default     = ""
}

variable "streaming_units" {
  description = "Number of streaming units for Stream Analytics."
  type        = number
  default     = 6
}
variable "tags" {
  description = "Additional tags to merge with common tags."
  type        = map(string)
  default     = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
