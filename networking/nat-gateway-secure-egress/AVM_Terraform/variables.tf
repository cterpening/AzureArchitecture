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

variable "workload_subnet_prefix" {
  type    = string
  default = "10.0.1.0/24"
}

variable "bastion_subnet_prefix" {
  type    = string
  default = "10.0.255.0/26"
}

variable "public_ip_prefix_length" {
  description = "Public IP prefix length (/28 = 16 IPs, /29 = 8 IPs, /30 = 4 IPs, /31 = 2 IPs)"
  type        = number
  default     = 31
}

variable "idle_timeout_minutes" {
  description = "NAT Gateway TCP idle timeout (4–120 minutes)"
  type        = number
  default     = 10
}

variable "flow_log_retention_days" {
  type    = number
  default = 7
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_legacy_nsg_flow_log" {
  description = "Keep an existing NSG flow log. Set true before upgrading an existing flow log. New NSG flow logs cannot be created in Azure."
  type        = bool
  default     = false
}

variable "legacy_network_watcher" {
  description = "Parent of an existing NSG flow log, read only when legacy logging is enabled. Omit to retain the original starter's watcher name and resource group."
  type = object({
    name                = string
    resource_group_name = string
  })
  default = null
  validation {
    condition     = var.legacy_network_watcher == null ? true : (trimspace(var.legacy_network_watcher.name) != "" && trimspace(var.legacy_network_watcher.resource_group_name) != "")
    error_message = "Supply both the existing watcher name and its resource group."
  }
}
