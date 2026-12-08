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
  description = "Project name for resource naming (max 14 lowercase alphanumeric)"
  type        = string

  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Project name must be 14 characters or fewer and contain only lowercase letters and numbers."
  }
}

variable "resource_suffix" {
  description = "Optional resource suffix override; defaults to random string"
  type        = string
  default     = ""
}

variable "admin_username" {
  description = "Administrator login username for MySQL Flexible Server"
  type        = string
  default     = "mysqladmin"
}

variable "admin_password" {
  description = "Administrator login password for MySQL Flexible Server (min 8 chars)"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.admin_password) >= 8
    error_message = "Administrator password must be at least 8 characters long."
  }
}

variable "sku_name" {
  description = "SKU tier and compute size for MySQL Flexible Server"
  type        = string
  default     = "B_Standard_B1ms"
}

variable "enable_ha" {
  description = "Enable High Availability (SameZone) for the MySQL Flexible Server"
  type        = bool
  default     = false
}
variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}
