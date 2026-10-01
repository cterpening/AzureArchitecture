variable "location" {
  type    = string
  default = "eastus2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "oaibatch"
}

variable "owner" {
  type    = string
  default = "ai-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "openai_sku" {
  description = "Azure OpenAI SKU name."
  type        = string
  default     = "S0"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
