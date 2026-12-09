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
  description = "Send additional AKS diagnostics to the workspace required by Defender for Containers."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
variable "data_classification" {
  type    = string
  default = "Confidential"
}

variable "workload" {
  type    = string
  default = "defender-containers"
}

variable "oidc_issuer_enabled" {
  description = "Enable the cluster OIDC issuer. Set this to true when adopting a cluster that already has an issuer."
  type        = bool
  default     = false
}
