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

variable "workload" {
  description = "Workload name used in resource naming."
  type        = string
  default     = "monitor"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "ops-team"
}

variable "cost_center" {
  description = "Cost center tag value."
  type        = string
  default     = "CC-000"
}

variable "data_classification" {
  description = "Data classification tag value."
  type        = string
  default     = "Internal"
}

variable "alert_email_address" {
  description = "Email address for alert notifications."
  type        = string
  default     = "ops-team@example.com"
}

variable "log_analytics_sku" {
  description = "Log Analytics workspace SKU."
  type        = string
  default     = "PerGB2018"
}

variable "log_retention_days" {
  description = "Log retention in days."
  type        = number
  default     = 30
}
