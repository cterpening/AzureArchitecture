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
  default = "govexempt"
}

variable "owner" {
  type    = string
  default = "governance-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "exemption_expiry_date" {
  description = "ISO 8601 date when the exemption expires (e.g., 2025-12-31T00:00:00Z)."
  type        = string
  default     = "2026-12-31T00:00:00Z"
}

variable "enable_monitoring" {
  description = "Enable monitoring resources (Log Analytics, UAMI, diagnostic settings)"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30
}
