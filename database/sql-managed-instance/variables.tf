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

variable "vnet_address_space" {
  type    = string
  default = "10.40.0.0/16"
}

variable "sqlmi_subnet_prefix" {
  type    = string
  default = "10.40.0.0/24"
}

variable "sqlmi_admin_login" {
  type    = string
  default = "sqladmin"
}

variable "sqlmi_admin_password" {
  type      = string
  sensitive = true
  default   = "ChangeMe123!"
}

variable "sqlmi_sku" {
  type    = string
  default = "GP_Gen5"
}

variable "sqlmi_vcores" {
  type    = number
  default = 4
}

variable "sqlmi_storage_size_gb" {
  type    = number
  default = 32
}
variable "tags" {
  type    = map(string)
  default = {}
}
