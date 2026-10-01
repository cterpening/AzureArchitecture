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
  default = "orbital"
}

variable "owner" {
  type    = string
  default = "space-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "norad_id" {
  description = "NORAD catalog number for the spacecraft."
  type        = number
  default     = 25544
}

variable "spacecraft_name" {
  description = "Spacecraft name."
  type        = string
  default     = "ISS"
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
