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

variable "origin_kind" {
  description = "Use an existing HTTPS origin, a storage static website, or a public media container for a separately served Static Web App."
  type        = string
  default     = "existing"

  validation {
    condition     = contains(["existing", "blob-website", "static-web-app-media"], var.origin_kind)
    error_message = "Select existing, blob-website, or static-web-app-media."
  }
}

variable "existing_origin_host_name" {
  description = "Optional public origin DNS hostname without a scheme or path. Required for existing. Supplying it in either storage mode reuses the original storage origin."
  type        = string
  default     = null

  validation {
    condition     = var.existing_origin_host_name == null ? true : can(regex("^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?([.][a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)+$", var.existing_origin_host_name))
    error_message = "Enter a DNS hostname without a scheme, port, path or trailing dot."
  }
}

variable "endpoint_name" {
  description = "Optional globally unique Front Door endpoint name. New storage modes derive a name from the resource group."
  type        = string
  default     = null
}

variable "static_web_app_location" {
  description = "Supported Static Web Apps region for a new app in static-web-app-media mode."
  type        = string
  default     = "eastus2"
}

variable "static_web_app_sku" {
  description = "SKU of a new Static Web App. The default follows the original app-plus-media starter."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Free", "Standard"], var.static_web_app_sku)
    error_message = "Use Free or Standard."
  }
}
