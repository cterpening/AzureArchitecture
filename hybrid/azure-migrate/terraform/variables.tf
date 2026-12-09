variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name"
  type        = string
  default     = "migrate"
}

variable "owner" {
  description = "Owner email / team"
  type        = string
  default     = "migration-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-MIG-001"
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

variable "additional_project_tags" {
  description = "Additional tags to retain on the migration project. The starter owns its six CAF tags."
  type        = map(string)
  default     = {}
}

variable "enable_utility_blob_logs" {
  description = "Send utility Blob read, write and delete events to Log Analytics when monitoring is enabled."
  type        = bool
  default     = false
}
