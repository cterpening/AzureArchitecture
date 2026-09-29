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
  default = "swa"
}

variable "owner" {
  type    = string
  default = "web-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "sku_tier" {
  description = "Static Web Apps SKU tier: Free or Standard."
  type        = string
  default     = "Standard"
}
