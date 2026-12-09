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
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "app_sku" {
  description = "App Service Plan SKU"
  type        = string
  default     = "B1"
}

variable "b2c_tenant_name" {
  description = "Azure AD B2C tenant name (e.g. mytenant.onmicrosoft.com)"
  type        = string
  default     = ""
}

variable "b2c_client_id" {
  description = "Application (client) ID registered in B2C tenant"
  type        = string
  default     = ""
}

variable "b2c_signin_policy" {
  description = "B2C sign-in user flow name (e.g. B2C_1_SignInSignUp)"
  type        = string
  default     = "B2C_1_SignInSignUp"
}
variable "tags" {
  type    = map(string)
  default = {}
}
