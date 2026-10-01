variable "location" {
  description = "Primary Azure region."
  type        = string
  default     = "eastus2"
}

variable "secondary_location" {
  description = "Secondary Azure region for geo-failover."
  type        = string
  default     = "westus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name used in resource naming."
  type        = string
  default     = "tm"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "network-team"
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

variable "routing_method" {
  description = "Traffic routing method (Priority, Weighted, Performance, Geographic, Subnet, MultiValue)."
  type        = string
  default     = "Priority"
}

variable "profile_name" {
  description = "Traffic Manager profile DNS label (must be globally unique)."
  type        = string
  default     = "tm-profile-dev-sandbox"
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
