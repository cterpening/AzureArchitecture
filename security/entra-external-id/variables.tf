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

variable "b2c_display_name" {
  type    = string
  default = "MyB2CTenant"
}

variable "b2c_domain" {
  type    = string
  default = "myb2ctenant.onmicrosoft.com"
}

variable "b2c_country_code" {
  type    = string
  default = "US"
}
variable "data_classification" {
  type    = string
  default = "Confidential"
}

variable "workload" {
  type    = string
  default = "entra-b2c"
}
