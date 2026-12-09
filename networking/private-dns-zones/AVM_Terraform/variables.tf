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
  default     = "dns"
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

variable "hub_address_space" {
  description = "Hub VNet address space."
  type        = string
  default     = "10.0.0.0/16"
}

variable "spoke_address_space" {
  description = "Spoke VNet address space."
  type        = string
  default     = "10.1.0.0/16"
}

variable "private_dns_zones" {
  description = "List of private DNS zone names to create."
  type        = list(string)
  default = [
    "privatelink.blob.core.windows.net",
    "privatelink.database.windows.net",
    "privatelink.vaultcore.azure.net",
    "privatelink.search.windows.net",
    "privatelink.azurecr.io",
  ]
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
