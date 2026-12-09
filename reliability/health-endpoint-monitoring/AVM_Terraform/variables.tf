variable "workload" {
  description = "Workload name used in resource naming"
  type        = string
  default     = "healthmon"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus2"
}

variable "owner" {
  description = "Team or individual responsible for this workload"
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing allocation"
  type        = string
  default     = "Engineering"
}

variable "data_classification" {
  description = "Data sensitivity classification"
  type        = string
  default     = "Internal"
}

variable "app_sku" {
  description = "App Service Plan SKU (at least S1 required for custom domains / web tests)"
  type        = string
  default     = "S1"
}

variable "health_path" {
  description = "URL path of the health probe endpoint"
  type        = string
  default     = "/health"
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}

variable "alert_email" {
  description = "Email address for availability alert notifications"
  type        = string
  default     = "platform-team@example.com"
}

variable "availability_threshold" {
  description = "Availability percentage below which an alert fires (0–100)"
  type        = number
  default     = 99
}

variable "tags" {
  description = "Additional tags to merge into all resources"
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
