variable "location" {
  type    = string
  default = "eastus2"
}
variable "dr_location" {
  description = "Secondary (DR) region"
  type        = string
  default     = "westus2"
}
variable "environment" {
  type    = string
  default = "prod"
}
variable "workload" {
  type    = string
  default = "siterecovery"
}
variable "owner" {
  type    = string
  default = "dr-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-DR-001"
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
