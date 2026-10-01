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
  default = "arcsql"
}
variable "owner" {
  type    = string
  default = "dba-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-DBA-001"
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
