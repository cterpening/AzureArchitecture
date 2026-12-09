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
  default = "cogsvcs"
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

variable "sku" {
  description = "Cognitive Services SKU (F0 = free, S0 = standard)."
  type        = string
  default     = "S0"
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID for diagnostics (optional)."
  type        = string
  default     = ""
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

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
