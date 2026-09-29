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
  default = "sfmanaged"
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

variable "admin_username" {
  type    = string
  default = "sfadmin"
}

variable "admin_password" {
  type      = string
  sensitive = true
  default   = "Password1234!"
}
