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
  default     = "advisor"
}

variable "owner" {
  description = "Owner email / team"
  type        = string
  default     = "governance-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-GOV-001"
}

variable "alert_email" {
  description = "Email for Advisor alerts"
  type        = string
  default     = "alerts@example.com"
}
