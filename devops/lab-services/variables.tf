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
  default     = "labsvc"
}

variable "owner" {
  description = "Owner email / team"
  type        = string
  default     = "education-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-EDU-001"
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

variable "admin_password" {
  description = "Administrator password for this workload."
  type        = string
  nullable    = false
  sensitive   = true
}

variable "resource_diagnostic_categories" {
  description = "Categories verified for this specific resource. Null keeps the workspace and skips the resource-level export."
  type = object({
    log_categories = optional(set(string), [])
    log_groups     = optional(set(string), [])
    metrics        = optional(set(string), [])
  })
  default = null

  validation {
    condition = var.resource_diagnostic_categories == null ? true : (
      length(setunion(var.resource_diagnostic_categories.log_categories, var.resource_diagnostic_categories.log_groups, var.resource_diagnostic_categories.metrics)) > 0 &&
      (length(var.resource_diagnostic_categories.log_categories) == 0 || length(var.resource_diagnostic_categories.log_groups) == 0)
    )
    error_message = "Supply at least one category, and choose either named logs or log groups."
  }
}
