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
variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "workload" {
  type    = string
  default = "aro"
}

variable "service_principal_client_id" {
  description = "Application ID of the OpenShift service principal."
  type        = string
  nullable    = false
}

variable "service_principal_client_secret" {
  description = "Client secret for the OpenShift service principal."
  type        = string
  nullable    = false
  sensitive   = true
}

variable "openshift_version" {
  description = "ARO installation version available in the target region (az aro get-versions --location <region>)."
  type        = string
  nullable    = false
}
