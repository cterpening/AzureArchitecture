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
  default = "maps"
}

variable "owner" {
  type    = string
  default = "app-team"
}

variable "cost_center" {
  type    = string
  default = "CC-000"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "maps_sku" {
  description = "Azure Maps SKU (S0 or G2)."
  type        = string
  default     = "G2"
}
