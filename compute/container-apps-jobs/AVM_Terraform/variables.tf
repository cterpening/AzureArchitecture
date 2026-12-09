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

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "job_image" {
  description = "Container image for job workers (e.g. mcr.microsoft.com/azure-cli:latest)"
  type        = string
  default     = "mcr.microsoft.com/azure-cli:latest"
}

variable "job_cpu" {
  description = "CPU allocation for job containers (e.g. 0.25, 0.5, 1.0)"
  type        = number
  default     = 0.5
}

variable "job_memory" {
  description = "Memory allocation for job containers (e.g. '1Gi', '0.5Gi')"
  type        = string
  default     = "1Gi"
}

variable "job_timeout_seconds" {
  description = "Max seconds a job replica can run before being terminated"
  type        = number
  default     = 1800
}

variable "job_retry_limit" {
  description = "Number of retries on job failure"
  type        = number
  default     = 2
}

variable "cron_expression" {
  description = "Cron expression for scheduled job (e.g. '0 */6 * * *' = every 6 hours)"
  type        = string
  default     = "0 */6 * * *"
}

variable "event_job_parallelism" {
  description = "Number of parallel replicas per event-driven job execution"
  type        = number
  default     = 1
}

variable "event_job_max_executions" {
  description = "Maximum concurrent event-driven job executions"
  type        = number
  default     = 10
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
