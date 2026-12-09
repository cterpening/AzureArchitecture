variable "resource_group_name" { type = string }
variable "name_prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,16}$", var.name_prefix))
    error_message = "Use 3–17 lowercase letters and digits beginning with a letter."
  }
}
variable "web_subnet_id" { type = string }
variable "web_subnet_cidr" {
  type = string
  validation {
    condition     = try(cidrhost(var.web_subnet_cidr, 0) == split("/", var.web_subnet_cidr)[0] && tonumber(split("/", var.web_subnet_cidr)[1]) > 0 && !strcontains(var.web_subnet_cidr, ":"), false)
    error_message = "Use the exact network-aligned IPv4 web subnet CIDR."
  }
}
variable "netapp_subnet_id" { type = string }
variable "mysql_subnet_id" { type = string }
variable "mysql_private_dns_zone_id" { type = string }
variable "gateway_backend_pool_id" { type = string }
variable "gallery_image_version_id" { type = string }
variable "identity_id" { type = string }
variable "identity_client_id" { type = string }
variable "admin_ssh_public_key" { type = string }
variable "admin_username" {
  type    = string
  default = "moodleops"
}
variable "wwwroot" {
  type = string
  validation {
    condition     = can(regex("^https://[a-z0-9.-]+$", var.wwwroot))
    error_message = "Provide the public HTTPS origin without a trailing slash."
  }
}
variable "app_image_id" {
  type = string
  validation {
    condition     = can(regex("^sha256:[a-f0-9]{64}$", var.app_image_id))
    error_message = "Provide the immutable Docker image ID baked into the gallery image."
  }
}
variable "database_secret_uri" {
  type = string
  validation {
    condition     = can(regex("^https://[a-zA-Z0-9-]+\\.vault\\.azure\\.net/secrets/[a-zA-Z0-9-]+$", var.database_secret_uri))
    error_message = "Use a versionless Azure public-cloud Key Vault secret URI."
  }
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
variable "bootstrap_host_cidr" {
  type    = string
  default = null
  validation {
    condition     = var.bootstrap_host_cidr == null || try(can(cidrnetmask(var.bootstrap_host_cidr)) && endswith(var.bootstrap_host_cidr, "/32"), false)
    error_message = "Temporary NFS root access requires a single IPv4 /32."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
variable "log_analytics_workspace_id" {
  type    = string
  default = null
  validation {
    condition     = var.log_analytics_workspace_id == null || can(regex("(?i)^/subscriptions/[a-f0-9-]{36}/resourceGroups/[^/]+/providers/Microsoft[.]OperationalInsights/workspaces/[^/]+$", var.log_analytics_workspace_id))
    error_message = "Supply the full resource ID of an existing Log Analytics workspace."
  }
}
