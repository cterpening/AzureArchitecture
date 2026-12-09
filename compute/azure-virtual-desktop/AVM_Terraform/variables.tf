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
  default     = "dev"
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
  description = "Optional resource name suffix"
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
  default     = "IT-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "IT"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Must be 30-730."
  }
}

variable "vnet_address_space" {
  description = "VNet address space"
  type        = string
  default     = "10.20.0.0/16"
}

variable "session_host_subnet_prefix" {
  description = "Session host subnet prefix"
  type        = string
  default     = "10.20.1.0/24"
}

variable "host_pool_type" {
  description = "AVD host pool type (Pooled or Personal)"
  type        = string
  default     = "Pooled"
  validation {
    condition     = contains(["Pooled", "Personal"], var.host_pool_type)
    error_message = "Must be Pooled or Personal."
  }
}

variable "load_balancer_type" {
  description = "Load balancing algorithm (BreadthFirst or DepthFirst)"
  type        = string
  default     = "BreadthFirst"
}

variable "max_sessions_allowed" {
  description = "Max sessions per session host"
  type        = number
  default     = 10
}

variable "session_host_count" {
  description = "Number of session host VMs"
  type        = number
  default     = 2
}

variable "session_host_size" {
  description = "Session host VM size"
  type        = string
  default     = "Standard_D4s_v4"
}

variable "admin_username" {
  description = "Local admin username for session hosts"
  type        = string
  default     = "avdadmin"
}

variable "admin_password" {
  description = "Local admin password for session hosts"
  type        = string
  sensitive   = true
  nullable    = false
}

variable "domain_name" {
  description = "Active Directory domain name for domain join (optional)"
  type        = string
  default     = ""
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
