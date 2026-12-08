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
variable "managing_principal_id" {
  description = "Object ID of the MSP security group/user to delegate access."
  type        = string
  default     = "00000000-0000-0000-0000-000000000001"
}

variable "managing_tenant_id" {
  description = "The tenant ID of the managing service provider (MSP/CSP)."
  type        = string
  default     = "00000000-0000-0000-0000-000000000000"
}

variable "workload" {
  type    = string
  default = "lighthouse"
}
