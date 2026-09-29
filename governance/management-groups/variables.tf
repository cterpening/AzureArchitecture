variable "root_management_group_id" {
  description = "Tenant Root Group ID (from Azure Portal > Management Groups)"
  type        = string
  default     = "mg-root"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload prefix"
  type        = string
  default     = "contoso"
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
