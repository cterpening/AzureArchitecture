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
  default = "lighthouse"
}

variable "owner" {
  type    = string
  default = "governance-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "managing_tenant_id" {
  description = "The tenant ID of the managing service provider (MSP/CSP)."
  type        = string
  default     = "00000000-0000-0000-0000-000000000000"
}

variable "managing_principal_id" {
  description = "Object ID of the MSP security group/user to delegate access."
  type        = string
  default     = "00000000-0000-0000-0000-000000000001"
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
