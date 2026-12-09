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
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "openai_location" {
  type        = string
  default     = "eastus"
  description = "Region where Azure OpenAI is available"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "apim_sku" {
  type    = string
  default = "Developer_1"
}

variable "apim_publisher_name" {
  type    = string
  default = "Platform Team"
}

variable "apim_publisher_email" {
  type    = string
  default = "platform@example.com"
}

variable "openai_capacity_tpm" {
  type        = number
  default     = 30
  description = "Tokens per minute capacity (in thousands)"
}

variable "token_limit_per_minute" {
  type        = number
  default     = 10000
  description = "Per-subscription token throttling limit per minute"
  validation {
    condition     = var.token_limit_per_minute >= 1 && floor(var.token_limit_per_minute) == var.token_limit_per_minute
    error_message = "Use a positive whole number of tokens per minute."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "capture_message_content" {
  type        = bool
  default     = false
  description = "Opt in to logging up to 4096 bytes each of prompts and completions per message when monitoring is enabled."
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
