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
variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "workload" {
  type    = string
  default = "aro"
}

variable "service_principal_client_id" {
  description = "Application ID of the OpenShift service principal."
  type        = string
  nullable    = false
}

variable "service_principal_client_secret" {
  description = "Client secret for the OpenShift service principal."
  type        = string
  nullable    = false
  sensitive   = true
}

variable "openshift_version" {
  description = "ARO installation version available in the target region (az aro get-versions --location <region>)."
  type        = string
  nullable    = false
}

variable "worker_count" {
  description = "Initial number of ARO workers from the workload sizing plan."
  type        = number
  default     = 3
  nullable    = false
  validation {
    condition     = floor(var.worker_count) == var.worker_count && var.worker_count >= 3 && var.worker_count <= 50
    error_message = "ARO creation requires an integer worker count from 3 to 50."
  }
}

variable "worker_vm_size" {
  description = "Initial worker SKU supported by ARO in the target region."
  type        = string
  default     = "Standard_D4s_v3"
  nullable    = false
  validation {
    condition     = length(trimspace(var.worker_vm_size)) > 0
    error_message = "Supply an ARO-supported worker VM size."
  }
}

variable "resource_diagnostic_categories" {
  description = "Categories verified for this specific resource. Null keeps the workspace and skips the resource-level export."
  type = object({
    log_categories = optional(set(string), [])
    log_groups     = optional(set(string), [])
    metrics        = optional(set(string), [])
  })
  default = null

  validation {
    condition = var.resource_diagnostic_categories == null ? true : (
      length(setunion(var.resource_diagnostic_categories.log_categories, var.resource_diagnostic_categories.log_groups, var.resource_diagnostic_categories.metrics)) > 0 &&
      (length(var.resource_diagnostic_categories.log_categories) == 0 || length(var.resource_diagnostic_categories.log_groups) == 0)
    )
    error_message = "Supply at least one category, and choose either named logs or log groups."
  }
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
