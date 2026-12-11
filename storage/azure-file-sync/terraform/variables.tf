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

variable "private_network" {
  description = "Endpoint subnet, linked DNS zones and the current account and sync service access policy. Enable restrict_public_access after verifying the private routes."
  type = object({
    subnet_id              = string
    file_zone_id           = string
    sync_zone_id           = string
    restrict_public_access = optional(bool, false)
    baseline = object({
      public_network_access = string
      default_action        = string
      bypass                = set(string)
      ip_rules              = set(string)
      subnet_ids            = set(string)
      resource_access_rules = set(object({
        resource_id = string
        tenant_id   = string
      }))
      incoming_traffic_policy = string
    })
  })
  default = null
  validation {
    condition = var.private_network == null ? true : try(
      contains(["Enabled", "Disabled"], var.private_network.baseline.public_network_access) &&
      contains(["Allow", "Deny"], var.private_network.baseline.default_action) &&
      contains(["AllowAllTraffic", "AllowVirtualNetworksOnly"], var.private_network.baseline.incoming_traffic_policy) &&
      alltrue([for bypass in var.private_network.baseline.bypass : contains(["Logging", "Metrics", "AzureServices"], bypass)]) &&
      var.private_network.baseline.ip_rules != null && var.private_network.baseline.subnet_ids != null &&
      alltrue([for rule in var.private_network.baseline.resource_access_rules : rule.resource_id != null && rule.tenant_id != null]),
      false
    )
    error_message = "Supply the current storage public access setting, firewall action, bypasses (empty for None), IP, subnet and resource-instance rules, and the Storage Sync Service incoming traffic policy."
  }
}
