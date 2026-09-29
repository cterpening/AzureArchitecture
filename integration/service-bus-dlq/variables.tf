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
  default = "sbdlq"
}

variable "owner" {
  type    = string
  default = "integration-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "max_delivery_count" {
  description = "Maximum delivery count before message moves to DLQ."
  type        = number
  default     = 5
}
