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
    condition     = length(var.project_name) <= 10 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 10 chars (Batch account name = 'batch'+name+suffix)."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "render_vm_size" {
  description = "VM size for render nodes: Standard_D4s_v3, Standard_F16s_v2, Standard_NV6"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "render_node_count" {
  description = "Number of dedicated render nodes"
  type        = number
  default     = 2
}

variable "render_spot_node_count" {
  description = "Number of low-priority (spot) nodes on the dedicated pool"
  type        = number
  default     = 0
}

variable "spot_pool_max_nodes" {
  description = "Max low-priority nodes on the spot pool"
  type        = number
  default     = 10
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
