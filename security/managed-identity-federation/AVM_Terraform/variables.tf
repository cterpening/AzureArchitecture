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
  default = "midfed"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "aks_oidc_issuer_url" {
  description = "OIDC issuer URL from the AKS cluster (aks.oidc_issuer_url)."
  type        = string
  default     = "https://placeholder.oidc.eastus2.azmk8s.io"
}

variable "service_account_name" {
  description = "Kubernetes service account name for federation."
  type        = string
  default     = "workload-sa"
}

variable "service_account_namespace" {
  description = "Kubernetes namespace for the service account."
  type        = string
  default     = "default"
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

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
