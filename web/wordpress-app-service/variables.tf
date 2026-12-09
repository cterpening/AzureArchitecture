variable "resource_group_name" { type = string }
variable "name_prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,14}$", var.name_prefix))
    error_message = "Use 3–15 lowercase letters and digits, starting with a letter."
  }
}
variable "bootstrap_vault_name" { type = string }
variable "mysql_admin_password" {
  type      = string
  sensitive = true
  ephemeral = true
}
variable "mysql_admin_password_version" {
  type    = number
  default = 1
}
variable "admin_email" { type = string }
variable "admin_user" {
  type    = string
  default = "siteowner"
}
variable "image_tag" {
  type    = string
  default = "8.4_20261119.5.tuxprod"
}
variable "network_cidr" {
  type    = string
  default = "10.40.0.0/24"
  validation {
    condition     = can(cidrnetmask(var.network_cidr)) && try(tonumber(split("/", var.network_cidr)[1]) <= 25, false)
    error_message = "Use a non-overlapping IPv4 CIDR of /25 or larger for the two subnets."
  }
}
variable "site_enabled" {
  type    = bool
  default = false
}
variable "worker_count" {
  type    = number
  default = 1
  validation {
    condition     = var.worker_count >= 1 && var.worker_count <= 30 && floor(var.worker_count) == var.worker_count
    error_message = "Use 1–30 workers."
  }
}
variable "enable_database_ha" {
  type    = bool
  default = false
}
variable "enable_front_door" {
  type    = bool
  default = false
}
variable "backup_retention_days" {
  type    = number
  default = 7
  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "MySQL backups support retention of 1–35 days."
  }
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "data_classification" {
  type    = string
  default = "Internal"
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "edge_admin_cidrs" {
  type    = list(string)
  default = []
  validation {
    condition     = alltrue([for cidr in var.edge_admin_cidrs : can(cidrhost(cidr, 0))])
    error_message = "Each administrative source must be a CIDR."
  }
}

variable "log_analytics_workspace_id" {
  type        = string
  default     = null
  description = "Optional existing Log Analytics workspace to receive web requests and container console logs."
}

variable "route_all_traffic_via_vnet" {
  type        = bool
  default     = false
  description = "Route Linux app traffic through the integration VNet when resolving secrets from a network-restricted Key Vault."
}
