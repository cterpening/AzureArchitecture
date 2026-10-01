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
  default = "sqlledger"
}

variable "owner" {
  type    = string
  default = "data-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Confidential"
}

variable "sql_admin_login" {
  description = "SQL Server administrator login."
  type        = string
  default     = "sqladmin"
}

variable "sql_admin_password" {
  description = "SQL Server administrator password."
  type        = string
  sensitive   = true
  default     = "P@ssw0rd1234!"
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
