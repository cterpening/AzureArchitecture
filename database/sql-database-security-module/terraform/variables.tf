variable "resource_group_name" {
  type = string
}
variable "location" {
  type = string
}
variable "sql_server_name" {
  type = string
}
variable "sql_admin_username" {
  type = string
}
variable "sql_admin_password" {
  description = "Pass the SQL administrator password via a secret input. The write-only argument keeps it out of state and saved plans."
  type        = string
  sensitive   = true
  ephemeral   = true
}
variable "sql_admin_password_version" {
  description = "Increment to rotate the write-only password."
  type        = number
  default     = 1
}
variable "sql_aad_admin_login" {
  type = string
}
variable "sql_aad_admin_object_id" {
  type = string
}
variable "database_name" {
  type    = string
  default = "AppDatabase"
}
variable "database_sku" {
  type    = string
  default = "S0"
  validation {
    condition     = contains(["Basic", "S0", "S1", "S2", "S3", "P1", "P2", "P4"], var.database_sku)
    error_message = "Select a supported Basic, Standard or Premium DTU tier."
  }
}
variable "database_max_size_gb" {
  type    = number
  default = 2
}
variable "enable_zone_redundancy" {
  type    = bool
  default = false
}
variable "backup_retention_days" {
  type    = number
  default = 30
  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 35 && floor(var.backup_retention_days) == var.backup_retention_days
    error_message = "Choose an integer between 7 and 35 days."
  }
}
variable "enable_long_term_retention" {
  type    = bool
  default = true
}
variable "enable_threat_detection" {
  type    = bool
  default = true
}
variable "threat_detection_email" {
  type    = string
  default = null
}
variable "enable_auditing" {
  type    = bool
  default = true
}
variable "audit_storage" {
  description = "Existing audit storage account ID and HTTPS blob endpoint from that same account."
  type        = object({ id = string, blob_endpoint = string })
  default     = null
  validation {
    condition = var.audit_storage == null ? true : (
      can(regex("(?i)^/subscriptions/[0-9a-f-]+/resourceGroups/[^/]+/providers/Microsoft.Storage/storageAccounts/[a-z0-9]+$", var.audit_storage.id)) &&
      startswith(var.audit_storage.blob_endpoint, "https://")
    )
    error_message = "Supply the storage account's full ARM ID and HTTPS blob endpoint."
  }
}
variable "enable_diagnostics" {
  type    = bool
  default = true
}
variable "log_analytics_workspace_id" {
  type    = string
  default = null
}
variable "enable_private_endpoint" {
  type    = bool
  default = true
}
variable "private_endpoint_subnet_id" {
  type    = string
  default = null
}
variable "vnet_id" {
  type    = string
  default = null
}
variable "private_dns_zone_name" {
  description = "Private SQL DNS zone for the target Azure cloud."
  type        = string
  default     = "privatelink.database.windows.net"
}
variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Choose dev, staging or prod."
  }
}
variable "workload_name" {
  type    = string
  default = "sql"
}
variable "tags" {
  type    = map(string)
  default = {}
}
