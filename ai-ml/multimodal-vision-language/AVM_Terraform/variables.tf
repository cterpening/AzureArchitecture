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
  description = "Region for OpenAI — must be a supported OpenAI region."
  type        = string
  default     = "eastus"
}

variable "model_name" {
  description = "Azure OpenAI model ID for vision and chat."
  type        = string
  default     = "gpt-5.1"
  nullable    = false
}

variable "model_version" {
  description = "Azure model version available for the selected model and region."
  type        = string
  default     = "2025-11-13"
  nullable    = false
}

variable "deployment_name" {
  description = "Deployment alias used by API clients. The default preserves the original endpoint route."
  type        = string
  default     = "gpt-4o"
  nullable    = false
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "gpt4o_capacity_tpm" {
  description = "Regional Standard model deployment capacity in Azure quota units."
  type        = number
  default     = 10
}

variable "apim_sku" {
  description = "APIM SKU tier: Developer, Basic, Standard, Premium"
  type        = string
  default     = "Developer"
}

variable "apim_publisher_name" {
  type    = string
  default = "Platform Team"
}

variable "apim_publisher_email" {
  type    = string
  default = "platform@example.com"
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
