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
  default     = "srch"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "ai-platform-team"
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

variable "search_sku" {
  description = "Azure AI Search SKU (free, basic, standard, standard2, standard3)."
  type        = string
  default     = "standard"
}

variable "replica_count" {
  description = "Number of replicas for the search service."
  type        = number
  default     = 1
}

variable "partition_count" {
  description = "Number of partitions for the search service."
  type        = number
  default     = 1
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
