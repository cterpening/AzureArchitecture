variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "eastus2"
}

variable "producer_export" {
  description = "Optional single NFSv3 writer export. Bootstrap root access is limited to a single host before object publication."
  type = object({
    client_cidr    = string
    bootstrap_root = optional(bool, false)
  })
  default = null
  validation {
    condition = var.producer_export == null ? true : try(
      cidrnetmask(var.producer_export.client_cidr) != "0.0.0.0" &&
      cidrhost(var.producer_export.client_cidr, 0) == split("/", var.producer_export.client_cidr)[0] &&
      (!var.producer_export.bootstrap_root || endswith(var.producer_export.client_cidr, "/32")),
      false
    )
    error_message = "Use a network-aligned IPv4 producer CIDR with a nonzero prefix. Bootstrap root requires a /32 host."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name used in resource naming."
  type        = string
  default     = "netapp"
}

variable "owner" {
  description = "Owner tag value."
  type        = string
  default     = "platform-team"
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

variable "address_space" {
  description = "VNet address space."
  type        = string
  default     = "10.10.0.0/16"
}

variable "netapp_subnet_prefix" {
  description = "Subnet prefix delegated to Azure NetApp Files."
  type        = string
  default     = "10.10.1.0/24"
}

variable "service_level" {
  description = "NetApp Files service level (Standard, Premium, Ultra)."
  type        = string
  default     = "Standard"
}

variable "pool_size_tib" {
  description = "Capacity pool size in TiB (min 4)."
  type        = number
  default     = 4
}

variable "volume_size_gb" {
  description = "Volume quota in GiB."
  type        = number
  default     = 100
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID for diagnostics."
  type        = string
  default     = ""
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

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
