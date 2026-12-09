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

variable "sku_name" {
  description = "Notification Hubs namespace SKU: Free or Standard"
  type        = string
  default     = "Standard"
}

variable "apns_application_mode" {
  type    = string
  default = "Sandbox"
}

variable "apns_bundle_id" {
  type    = string
  default = ""
}

variable "apns_key_id" {
  type      = string
  default   = ""
  sensitive = true
}

variable "apns_team_id" {
  type    = string
  default = ""
}

variable "apns_token" {
  type      = string
  default   = ""
  sensitive = true
}

variable "gcm_api_key" {
  type      = string
  default   = ""
  sensitive = true
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "namespace_log_storage_account_id" {
  description = "Existing same-region storage account for Notification Hubs namespace operational logs. Omit to skip archiving namespace logs."
  type        = string
  default     = null
}
