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
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "dr_location" {
  type        = string
  default     = "westus"
  description = "Secondary Azure region for DR"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "backup_retention_days" {
  type        = number
  default     = 30
  description = "Daily backup retention in days"
}

variable "backup_weekly_count" {
  type        = number
  default     = 12
  description = "Weekly backup retention count"
}

variable "backup_monthly_count" {
  type        = number
  default     = 12
  description = "Monthly backup retention count"
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
