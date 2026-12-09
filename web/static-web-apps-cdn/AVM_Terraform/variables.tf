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

variable "static_web_app_location" {
  description = "SWA is a global resource; valid locations: centralus, eastus2, eastasia, westeurope, westus2"
  type        = string
  default     = "eastus2"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "swa_sku_tier" {
  description = "Free or Standard"
  type        = string
  default     = "Standard"
}

variable "swa_sku_size" {
  description = "Free or Standard"
  type        = string
  default     = "Standard"
}

variable "cdn_sku" {
  description = "SKU of the existing Microsoft classic CDN profile. New deployments use the separate Front Door Standard starter."
  type        = string
  default     = "Standard_Microsoft"

  validation {
    condition     = var.cdn_sku == "Standard_Microsoft"
    error_message = "Only an existing Standard_Microsoft classic profile is supported."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
