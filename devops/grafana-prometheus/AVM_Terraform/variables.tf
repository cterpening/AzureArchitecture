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
  default     = "grafana"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "platform-team"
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

variable "grafana_sku" {
  description = "Azure Managed Grafana SKU (Standard or Essential)."
  type        = string
  default     = "Standard"
}

variable "grafana_admin_object_ids" {
  description = "List of Azure AD object IDs to assign the Grafana Admin role."
  type        = list(string)
  default     = []
}

variable "prometheus_retention_days" {
  description = "Azure Monitor managed Prometheus retention in days."
  type        = number
  default     = 8
}

variable "enable_monitoring" {
  description = "Monitoring is the core function of this pattern and is always enabled. This variable exists for interface consistency with other patterns."
  type        = bool
  default     = true
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
