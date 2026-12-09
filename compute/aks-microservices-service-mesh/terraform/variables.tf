variable "project_name" {
  description = "Project name used for resource naming (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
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
  default     = "Platform-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Engineering"
}

variable "log_retention_days" {
  description = "Log Analytics retention days"
  type        = number
  default     = 30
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
  description = "System node pool count"
  type        = number
  default     = 3
}

variable "system_node_vm_sku" {
  description = "System node pool VM SKU"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "user_node_count" {
  description = "User node pool count"
  type        = number
  default     = 3
}

variable "user_node_vm_sku" {
  description = "User node pool VM SKU"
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
  default     = 1
}

variable "node_max_count" {
  description = "Max nodes (autoscaler)"
  type        = number
  default     = 10
}

variable "service_mesh_mode" {
  description = "Service mesh mode: Istio or None"
  type        = string
  default     = "Istio"
  validation {
    condition     = contains(["Istio", "None"], var.service_mesh_mode)
    error_message = "Must be Istio or None."
  }
}

variable "enable_ingress_gateway" {
  description = "Enable Istio ingress gateway"
  type        = bool
  default     = true
}

variable "vnet_address_space" {
  description = "VNet address space"
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "aks_subnet_prefix" {
  description = "AKS nodes subnet prefix"
  type        = string
  default     = "10.10.1.0/24"
}

variable "pod_subnet_prefix" {
  description = "AKS pods subnet prefix (Azure CNI overlay)"
  type        = string
  default     = "10.10.2.0/24"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "istio_revisions" {
  description = "AKS Istio control plane revisions supported in the cluster region. Supply one revision or two during a canary upgrade."
  type        = list(string)
  default     = []
  nullable    = false
  validation {
    condition     = length(var.istio_revisions) <= 2 && length(distinct(var.istio_revisions)) == length(var.istio_revisions) && alltrue([for revision in var.istio_revisions : can(regex("^asm-[0-9]+-[0-9]+$", revision))])
    error_message = "Supply up to two distinct AKS Istio revisions, such as asm-1-28."
  }
}
