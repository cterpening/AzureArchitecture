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
  default = "arcsql"
}
variable "owner" {
  type    = string
  default = "dba-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-DBA-001"
}
