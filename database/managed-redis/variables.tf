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

variable "capacity" {
  description = "Redis cache capacity (number of cache units for the chosen family/sku)."
  type        = number
  default     = 1
}

variable "vnet_cidr" {
  description = "CIDR for the virtual network."
  type        = string
  default     = "10.0.0.0/16"
}

variable "redis_subnet_cidr" {
  description = "CIDR for the Redis private endpoint subnet."
  type        = string
  default     = "10.0.1.0/24"
}
variable "tags" {
  description = "Additional tags to merge with common tags."
  type        = map(string)
  default     = {}
}
