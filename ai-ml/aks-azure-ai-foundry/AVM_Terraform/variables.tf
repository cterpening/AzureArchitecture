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
variable "aks_subnet_prefix" {
  description = "AKS nodes subnet prefix"
  type        = string
  default     = "10.30.1.0/24"
}

variable "cpu_node_count" {
  description = "CPU node pool count"
  type        = number
  default     = 2
}

variable "cpu_node_vm_sku" {
  description = "CPU node VM SKU"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "enable_gpu_nodes" {
  description = "Deploy GPU node pool (expensive — disable for dev)"
  type        = bool
  default     = false
}

variable "gpu_node_count" {
  description = "GPU node pool count"
  type        = number
  default     = 1
}

variable "gpu_node_vm_sku" {
  description = "GPU node VM SKU"
  type        = string
  default     = "Standard_NC6s_v3"
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version"
  type        = string
  default     = null
}

variable "openai_deployments" {
  description = "List of OpenAI model deployments"
  type = list(object({
    name     = string
    model    = string
    version  = string
    capacity = number
  }))
  # rev B: gpt-4o 2024-05-13 → 2024-11-20; text-embedding-ada-002 → text-embedding-3-large
  default = [
    { name = "gpt-4o", model = "gpt-4o", version = "2024-11-20", capacity = 10 },
    { name = "text-embedding-3-large", model = "text-embedding-3-large", version = "1", capacity = 30 }
  ]
}

variable "pod_subnet_prefix" {
  description = "AKS pods subnet prefix"
  type        = string
  default     = "10.30.2.0/24"
}

variable "project_name" {
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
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

variable "vnet_address_space" {
  description = "VNet address space"
  type        = list(string)
  default     = ["10.30.0.0/16"]
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
