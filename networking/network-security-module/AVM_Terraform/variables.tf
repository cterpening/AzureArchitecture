variable "resource_group_name" {
  type        = string
  description = "Existing resource group for the VNet, NSGs and diagnostic settings."
}
variable "location" {
  type        = string
  description = "Azure region for the VNet and NSGs."
}
variable "vnet_name" {
  type = string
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
  default = "app"
}
variable "vnet_address_space" {
  type    = string
  default = "10.0.0.0/16"
}
variable "subnet_prefixes" {
  type = object({ web = string, app = string, data = string, management = string })
  default = {
    web        = "10.0.1.0/24"
    app        = "10.0.2.0/24"
    data       = "10.0.3.0/24"
    management = "10.0.4.0/24"
  }
}
variable "allow_internet_to_web" {
  type    = bool
  default = true
}
variable "management_source_ip" {
  type        = string
  default     = null
  description = "Trusted IPv4 address or CIDR permitted to use RDP. Omit to deny."
  validation {
    condition     = var.management_source_ip == null ? true : can(cidrnetmask(strcontains(var.management_source_ip, "/") ? var.management_source_ip : "${var.management_source_ip}/32"))
    error_message = "Supply an IPv4 address or CIDR."
  }
}
variable "enable_service_endpoints" {
  type    = bool
  default = true
}
variable "custom_dns_servers" {
  type    = list(string)
  default = []
}
variable "ddos_protection_plan_id" {
  type        = string
  default     = null
  description = "Existing DDoS Network Protection plan ID. Omit to retain basic protection."
}
variable "log_analytics_workspace_id" {
  type    = string
  default = null
}
variable "tags" {
  type    = map(string)
  default = {}
}
variable "legacy_nsg_flow_logs" {
  description = "Existing web and data NSG flow logs to import and maintain. New NSG flow logs are closed to creation."
  type = object({
    network_watcher_name                = string
    network_watcher_resource_group_name = string
    storage_account_id                  = string
    workspace_guid                      = string
    workspace_region                    = string
    retention_days                      = optional(number, 90)
  })
  default = null
  validation {
    condition     = var.legacy_nsg_flow_logs == null ? true : (var.legacy_nsg_flow_logs.retention_days >= 30 && var.legacy_nsg_flow_logs.retention_days <= 365)
    error_message = "Choose flow log retention from 30 to 365 days."
  }
}
