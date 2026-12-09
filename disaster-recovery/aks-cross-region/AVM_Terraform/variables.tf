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

variable "location_secondary" {
  type    = string
  default = "westus2"
}
variable "workload" {
  type    = string
  default = "aks-dr"
}

variable "secondary_resource_group_name" {
  description = "Existing estate override for the distinct secondary resource group name."
  type        = string
  default     = null
}

variable "ingress_targets" {
  description = "Public ingress hostnames serving the application's HTTPS /health route in both regions."
  type        = object({ primary = string, secondary = string })
  default     = null

  validation {
    condition     = var.ingress_targets == null ? true : alltrue([for hostname in values(var.ingress_targets) : length(trimspace(hostname)) > 0])
    error_message = "Supply both regional ingress hostnames, or omit ingress_targets."
  }
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
