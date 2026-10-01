
variable "location" {
  description = "Azure region for monitoring resources"
  type        = string
  default     = "eastus"
}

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

variable "managed_by" {
  description = "Tool managing this resource"
  type        = string
  default     = "Terraform"
}

variable "data_classification" {
  description = "Data classification label"
  type        = string
  default     = "Internal"
}

locals {
  # CAF-required tag keys in PascalCase (for scan compliance)
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = var.managed_by
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

variable "enable_monitoring" {
  description = "Enable monitoring resources (Log Analytics, UAMI, diagnostic settings)"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30
}
