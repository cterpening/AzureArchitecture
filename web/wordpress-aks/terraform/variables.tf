variable "resource_group_name" { type = string }
variable "name_prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,14}$", var.name_prefix))
    error_message = "Choose a globally unique 3–15 character lowercase alphanumeric prefix starting with a letter."
  }
}
variable "vault_name" { type = string }
variable "aks_oidc_issuer_url" {
  type = string
  validation {
    condition     = startswith(var.aks_oidc_issuer_url, "https://")
    error_message = "Supply the existing AKS cluster's discovery issuer URL."
  }
}
variable "private_endpoint_subnet_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.Network/virtualNetworks/[^/]+/subnets/[^/]+$", var.private_endpoint_subnet_id))
    error_message = "Supply a full private endpoint subnet resource ID reachable from AKS."
  }
}
variable "existing_mysql_dns_zone_id" {
  type    = string
  default = null
}
variable "mysql_admin_password" {
  type      = string
  sensitive = true
  ephemeral = true
}
variable "mysql_admin_password_version" {
  type    = number
  default = 1
}
variable "backup_retention_days" {
  type    = number
  default = 7
  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "Set 1–35 days of backup retention."
  }
}
variable "enable_database_ha" {
  type    = bool
  default = false
}
variable "log_analytics_workspace_id" {
  type    = string
  default = null
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "environment" {
  type    = string
  default = "dev"
}
variable "data_classification" {
  type    = string
  default = "Internal"
}
variable "tags" {
  type    = map(string)
  default = {}
}
