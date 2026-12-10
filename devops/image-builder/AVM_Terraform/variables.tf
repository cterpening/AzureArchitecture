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
  default = "imgbuilder"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "enable_monitoring" {
  description = "Create a Log Analytics workspace."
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

variable "image_generation" {
  description = "Hyper-V generation for new builds. V2 publishes to a separate image definition."
  type        = string
  default     = "V1"
  nullable    = false
  validation {
    condition     = contains(["V1", "V2"], var.image_generation)
    error_message = "Select V1 or V2."
  }
}
