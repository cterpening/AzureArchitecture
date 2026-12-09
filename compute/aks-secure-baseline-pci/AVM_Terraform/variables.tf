variable "project_name" {
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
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
  description = "Azure region"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional suffix override"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner tag"
  type        = string
  default     = "Security-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Security"
}

variable "log_retention_days" {
  description = "Log Analytics retention days"
  type        = number
  default     = 90
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Must be 30-730."
  }
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version"
  type        = string
  default     = null
}

variable "system_node_count" {
  description = "System node pool node count"
  type        = number
  default     = 3
}

variable "node_vm_sku" {
  description = "Node VM SKU"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "enable_auto_scaling" {
  description = "Enable cluster autoscaler"
  type        = bool
  default     = true
}

variable "node_min_count" {
  description = "Min nodes (autoscaler)"
  type        = number
  default     = 2
}

variable "node_max_count" {
  description = "Max nodes (autoscaler)"
  type        = number
  default     = 10
}

variable "vnet_address_space" {
  description = "VNet address space"
  type        = list(string)
  default     = ["10.20.0.0/16"]
}

variable "aks_subnet_prefix" {
  description = "AKS nodes subnet prefix"
  type        = string
  default     = "10.20.1.0/24"
}

variable "pod_subnet_prefix" {
  description = "AKS pods subnet prefix"
  type        = string
  default     = "10.20.2.0/24"
}

variable "fw_subnet_prefix" {
  description = "AzureFirewallSubnet prefix"
  type        = string
  default     = "10.20.3.0/26"
}

variable "fw_mgmt_subnet_prefix" {
  description = "AzureFirewallManagementSubnet prefix"
  type        = string
  default     = "10.20.3.64/26"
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
