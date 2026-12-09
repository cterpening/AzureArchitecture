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
  default     = "dbx"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "data-platform-team"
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

variable "databricks_sku" {
  description = "Databricks workspace SKU (standard, premium, trial)."
  type        = string
  default     = "premium"
}

variable "address_space" {
  description = "VNet address space."
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_prefix" {
  description = "Public subnet prefix for Databricks."
  type        = string
  default     = "10.20.1.0/24"
}

variable "private_subnet_prefix" {
  description = "Private subnet prefix for Databricks."
  type        = string
  default     = "10.20.2.0/24"
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID for diagnostics."
  type        = string
  default     = ""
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

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
