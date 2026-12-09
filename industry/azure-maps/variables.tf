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
  default = "maps"
}

variable "owner" {
  type    = string
  default = "app-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "maps_sku" {
  description = "Azure Maps Gen2 SKU."
  type        = string
  default     = "G2"

  validation {
    condition     = var.maps_sku == "G2"
    error_message = "Azure Maps requires the Gen2 G2 SKU. Gen1 tiers retired in September 2026."
  }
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
