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
  default = "workbooks"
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

variable "enable_monitoring" {
  description = "Monitoring is the core function of this pattern and is always enabled. This variable exists for interface consistency with other patterns."
  type        = bool
  default     = true
}
