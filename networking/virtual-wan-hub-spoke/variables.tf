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
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "hub_address_prefix" {
  description = "Address prefix for the Virtual WAN hub (/23 minimum)"
  type        = string
  default     = "10.0.0.0/23"
}

variable "spoke_a_cidr" {
  description = "Address space for workload-A spoke VNet"
  type        = string
  default     = "10.1.0.0/24"
}

variable "spoke_b_cidr" {
  description = "Address space for workload-B spoke VNet"
  type        = string
  default     = "10.2.0.0/24"
}

variable "deploy_firewall" {
  description = "Whether to deploy Azure Firewall in the vWAN hub"
  type        = bool
  default     = false
}
variable "tags" {
  type    = map(string)
  default = {}
}
