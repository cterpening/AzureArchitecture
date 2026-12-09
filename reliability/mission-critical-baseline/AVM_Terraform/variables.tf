variable "project_name" {
  description = "Project name used for resource naming (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Primary Azure region"
  type        = string
  default     = "eastus"
}

variable "secondary_location" {
  description = "Secondary Azure region for redundancy"
  type        = string
  default     = "westus2"
}

variable "resource_suffix" {
  description = "Optional suffix override; random 6-char string used when empty"
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 90
}

variable "owner" {
  description = "Owner tag value"
  type        = string
  default     = "Platform-Team"
}

variable "cost_center" {
  description = "CostCenter tag value"
  type        = string
  default     = "Engineering"
}

variable "tags" {
  description = "Additional tags merged onto every resource"
  type        = map(string)
  default     = {}
}

variable "aks_node_count" {
  description = "Initial node count per AKS node pool"
  type        = number
  default     = 3
}

variable "aks_vm_size" {
  description = "VM size for AKS system node pool"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "cosmos_consistency_level" {
  description = "Cosmos DB default consistency level"
  type        = string
  default     = "Session"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
