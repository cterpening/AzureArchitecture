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
  description = "Project name (max 14 chars, lowercase alphanumeric)."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{1,14}$", var.project_name))
    error_message = "project_name must be 1-14 lowercase alphanumeric characters."
  }
}

variable "resource_suffix" {
  description = "Optional resource suffix override."
  type        = string
  default     = ""
}

variable "cyclecloud_vm_size" {
  description = "VM size for the CycleCloud server."
  type        = string
  default     = "Standard_D4s_v3"
}

variable "ssh_public_key" {
  description = "SSH public key for the CycleCloud VM admin user."
  type        = string
  sensitive   = true
}

variable "vnet_cidr" {
  description = "CIDR for the virtual network."
  type        = string
  default     = "10.0.0.0/16"
}

variable "cyclecloud_subnet_cidr" {
  description = "CIDR for the CycleCloud server subnet."
  type        = string
  default     = "10.0.0.0/24"
}

variable "hpc_subnet_cidr" {
  description = "CIDR for the HPC compute nodes subnet."
  type        = string
  default     = "10.0.1.0/24"
}
variable "tags" {
  description = "Additional tags to merge with common tags."
  type        = map(string)
  default     = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
