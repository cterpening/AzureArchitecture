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

variable "inspected_backend_ssh_public_key" {
  description = "An RSA SSH public key enables the Azure Firewall path and its private HTTP backend VM."
  type        = string
  default     = null
  validation {
    condition     = var.inspected_backend_ssh_public_key == null || can(regex("^ssh-rsa [A-Za-z0-9+/=]+( |$)", var.inspected_backend_ssh_public_key))
    error_message = "Supply an RSA SSH public key for the backend VM."
  }
}
