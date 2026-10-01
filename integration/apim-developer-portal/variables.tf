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
  description = "Azure region"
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
  default     = "Platform-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Platform"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Must be 30-730."
  }
}

variable "apim_sku" {
  description = "API Management SKU"
  type        = string
  default     = "Developer"
  validation {
    condition     = contains(["Developer", "Basic", "Standard", "Premium", "Consumption"], var.apim_sku)
    error_message = "Must be Developer, Basic, Standard, Premium, or Consumption."
  }
}

variable "apim_sku_capacity" {
  description = "APIM SKU capacity (units)"
  type        = number
  default     = 1
}

variable "publisher_name" {
  description = "API publisher name"
  type        = string
  default     = "My Organisation"
}

variable "publisher_email" {
  description = "API publisher email"
  type        = string
  default     = "admin@example.com"
}

variable "virtual_network_type" {
  description = "VNet integration type (None, External, Internal)"
  type        = string
  default     = "None"
  validation {
    condition     = contains(["None", "External", "Internal"], var.virtual_network_type)
    error_message = "Must be None, External, or Internal."
  }
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
