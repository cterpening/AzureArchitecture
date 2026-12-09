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
variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "workload" {
  type    = string
  default = "apim-eg-fanout"
}

variable "webhook_urls" {
  description = "Optional HTTPS destinations keyed by handler-1 or handler-2. Keys are public subscription identifiers."
  type        = map(string)
  sensitive   = true
  nullable    = false
  default     = {}

  validation {
    condition = alltrue([
      for slot, url in var.webhook_urls :
      contains(["handler-1", "handler-2"], slot) && can(regex("(?i)^https://[^/?#@[:space:]]+([/?][^#[:space:]]*)?$", url))
    ])
    error_message = "Use handler-1 or handler-2 with a complete HTTPS webhook URL, without user information, whitespace or a fragment."
  }
}
