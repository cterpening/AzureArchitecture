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

variable "workload" {
  description = "Workload name used in resource naming."
  type        = string
  default     = "logicapp"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "integration-team"
}

variable "cost_center" {
  description = "Cost center tag value."
  type        = string
  default     = "CC-000"
}

variable "data_classification" {
  description = "Data classification tag value."
  type        = string
  default     = "Internal"
}

variable "vnet_address_space" {
  description = "VNet address space."
  type        = string
  default     = "10.40.0.0/16"
}

variable "logic_app_subnet_prefix" {
  description = "Subnet for Logic App VNet integration."
  type        = string
  default     = "10.40.1.0/24"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
