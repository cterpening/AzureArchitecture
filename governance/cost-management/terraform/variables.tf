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
  default = "costmgmt"
}

variable "owner" {
  type    = string
  default = "finance-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "monthly_budget_amount" {
  description = "Monthly budget amount in USD."
  type        = number
  default     = 1000
}

variable "budget_alert_email" {
  description = "Email address for budget alerts."
  type        = string
  default     = "finops@contoso.com"
}

variable "enable_monitoring" {
  description = "Monitoring is the core function of this pattern and is always enabled. This variable exists for interface consistency with other patterns."
  type        = bool
  default     = true
}
