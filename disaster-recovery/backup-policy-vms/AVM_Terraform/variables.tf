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

variable "backup_timezone" {
  description = "Timezone for backup schedule (e.g. UTC, Pacific Standard Time)"
  type        = string
  default     = "UTC"
}

variable "retention_daily_count" {
  description = "Number of daily recovery points to retain"
  type        = number
  default     = 7
}

variable "retention_weekly_count" {
  description = "Number of weekly recovery points to retain"
  type        = number
  default     = 4
}

variable "retention_monthly_count" {
  description = "Number of monthly recovery points to retain"
  type        = number
  default     = 12
}

variable "vm_ids" {
  description = "List of VM resource IDs to enroll in the backup policy"
  type        = list(string)
  default     = []
}
variable "data_classification" {
  description = "Data classification applied to every resource tag (Internal, Confidential, Public)"
  type        = string
  default     = "Internal"
}

variable "tags" {
  description = "Additional tags merged onto every resource (merged with common_tags)"
  type        = map(string)
  default     = {}
}

variable "workload" {
  description = "Workload name for resource naming"
  type        = string
  default     = "vm-backup"
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
