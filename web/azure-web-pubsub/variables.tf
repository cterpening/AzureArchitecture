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
  default     = "webpubsub"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "app-team"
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

variable "sku" {
  description = "Web PubSub SKU (Free_F1 or Standard_S1)."
  type        = string
  default     = "Free_F1"
}

variable "capacity" {
  description = "Number of units for the SKU."
  type        = number
  default     = 1
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID for diagnostics (optional)."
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
