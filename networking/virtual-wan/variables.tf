variable "location" {
  description = "Azure region for all Virtual WAN resources"
  type        = string
  default     = "eastus"
}

variable "hub_address_prefix" {
  description = "Address prefix for the Virtual Hub (must be /23 or larger)"
  type        = string
  default     = "10.0.0.0/23"
}

variable "spoke1_address_space" {
  description = "Address space for spoke 1 virtual network"
  type        = string
  default     = "10.10.0.0/16"
}

variable "spoke2_address_space" {
  description = "Address space for spoke 2 virtual network"
  type        = string
  default     = "10.20.0.0/16"
}

variable "enable_expressroute_gateway" {
  description = "Deploy an ExpressRoute Gateway in the Virtual Hub"
  type        = bool
  default     = false
}

variable "environment" {
  description = "Deployment environment name (e.g. prod, dev, staging)"
  type        = string
  default     = "prod"
}

variable "workload" {
  description = "Workload name used in resource naming and CAF tags"
  type        = string
  default     = "virtual-wan"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)"
  type        = string
  default     = "network-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)"
  type        = string
  default     = "CC-NET-001"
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
