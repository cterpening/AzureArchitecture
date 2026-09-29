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
  default     = "blueprints"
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
