variable "location" {
  type    = string
  default = "eastus2"
}
variable "dr_location" {
  description = "Secondary (DR) region"
  type        = string
  default     = "westus2"
}
variable "environment" {
  type    = string
  default = "prod"
}
variable "workload" {
  type    = string
  default = "siterecovery"
}
variable "owner" {
  type    = string
  default = "dr-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-DR-001"
}
