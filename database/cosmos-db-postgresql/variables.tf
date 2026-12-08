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

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "admin_password" {
  type      = string
  sensitive = true
  default   = "P@ssw0rd1234!"
}

variable "coordinator_storage_mb" {
  type    = number
  default = 131072
}

variable "coordinator_vcores" {
  type    = number
  default = 2
}

variable "node_count" {
  type    = number
  default = 2
}

variable "node_storage_mb" {
  type    = number
  default = 131072
}

variable "node_vcores" {
  type    = number
  default = 2
}

variable "ha_enabled" {
  type    = bool
  default = false
}
variable "tags" {
  type    = map(string)
  default = {}
}
