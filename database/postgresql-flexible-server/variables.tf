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

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "vnet_address_space" {
  type    = string
  default = "10.0.0.0/16"
}

variable "pg_subnet_prefix" {
  type    = string
  default = "10.0.1.0/24"
}

variable "pg_version" {
  description = "PostgreSQL major version"
  type        = string
  default     = "16"
}

variable "pg_admin_login" {
  type    = string
  default = "pgadmin"
}

variable "pg_sku_name" {
  description = "SKU: Standard_B1ms (dev), Standard_D4s_v3 (prod)"
  type        = string
  default     = "B_Standard_B1ms"
}

variable "pg_storage_mb" {
  description = "Storage in MB (32768 = 32 GB)"
  type        = number
  default     = 32768
}

variable "backup_retention_days" {
  type    = number
  default = 7
}

variable "geo_redundant_backup" {
  type    = bool
  default = false
}

variable "ha_mode" {
  description = "SameZone | ZoneRedundant | Disabled"
  type        = string
  default     = "Disabled"
}

variable "db_name" {
  type    = string
  default = "appdb"
}
variable "tags" {
  type    = map(string)
  default = {}
}
