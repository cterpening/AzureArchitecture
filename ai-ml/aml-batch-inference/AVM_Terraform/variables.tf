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
  description = "Enable optional diagnostics. The machine learning workspace requires Application Insights and its backing Log Analytics workspace."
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
    condition     = length(var.project_name) <= 10 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 10 chars."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "compute_cluster_vm_size" {
  description = "VM SKU for batch inference compute cluster"
  type        = string
  default     = "Standard_DS3_v2"
}

variable "compute_cluster_min_nodes" {
  type    = number
  default = 0
}

variable "compute_cluster_max_nodes" {
  type    = number
  default = 4
}

variable "acr_sku" {
  type    = string
  default = "Basic"
}
variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
