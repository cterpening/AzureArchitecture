variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)."
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)."
  type        = string
  default     = "CC-000"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostics, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}

variable "hub_address_prefix" {
  description = "Address prefix for the Virtual WAN hub (must be /23 or larger)"
  type        = string
  default     = "10.0.0.0/23"
}

variable "spoke1_address_space" {
  description = "Address space for spoke 1 VNet"
  type        = string
  default     = "10.1.0.0/16"
}

variable "spoke2_address_space" {
  description = "Address space for spoke 2 VNet"
  type        = string
  default     = "10.2.0.0/16"
}

variable "enable_expressroute_gateway" {
  description = "Deploy an ExpressRoute Gateway in the hub (requires Express Route circuit)"
  type        = bool
  default     = false
}
variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "tags" {
  description = "Additional tags merged onto all resources"
  type        = map(string)
  default     = {}
}

variable "workload" {
  description = "Workload name used in resource naming and CAF tags"
  type        = string
  default     = "virtual-wan"
}
