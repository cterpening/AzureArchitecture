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
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "resource_suffix" {
  description = "Optional resource name suffix"
  type        = string
  default     = ""
}

variable "service_bus_sku" {
  description = "Service Bus namespace SKU (Standard or Premium)"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Standard", "Premium"], var.service_bus_sku)
    error_message = "Must be Standard or Premium."
  }
}

variable "queues" {
  description = "Map of queues to create"
  type = map(object({
    max_size_in_megabytes = number
    default_message_ttl   = string
    enable_dead_lettering = bool
  }))
  default = {
    orders = {
      max_size_in_megabytes = 1024
      default_message_ttl   = "P14D"
      enable_dead_lettering = true
    }
    notifications = {
      max_size_in_megabytes = 1024
      default_message_ttl   = "P7D"
      enable_dead_lettering = true
    }
  }
}

variable "topics" {
  description = "Map of topics (only available on Standard/Premium)"
  type = map(object({
    max_size_in_megabytes = number
    subscriptions         = list(string)
  }))
  default = {
    events = {
      max_size_in_megabytes = 1024
      subscriptions         = ["consumer-a", "consumer-b"]
    }
  }
}
variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}
