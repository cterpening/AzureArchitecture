variable "location" {
  description = "Azure region for resource group."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name used in resource naming."
  type        = string
  default     = "svchealth"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "ops-team"
}

variable "cost_center" {
  description = "Cost center tag value."
  type        = string
  default     = "CC-000"
}

variable "data_classification" {
  description = "Data classification tag value."
  type        = string
  default     = "Internal"
}

variable "alert_email_address" {
  description = "Email address for Service Health alert notifications."
  type        = string
  default     = "ops-team@example.com"
}

variable "monitored_services" {
  description = "List of Azure service names to monitor (empty = all)."
  type        = list(string)
  default     = []
}

variable "monitored_regions" {
  description = "List of Azure regions to monitor for service health events."
  type        = list(string)
  default     = ["eastus2", "westus2", "Global"]
}

variable "enable_monitoring" {
  description = "Monitoring is the core function of this pattern and is always enabled. This variable exists for interface consistency with other patterns."
  type        = bool
  default     = true
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
