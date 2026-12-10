variable "gateway_origins" {
  description = "Two existing regional Application Gateway public IPs and their shared HTTPS listener. Enables priority DNS failover."
  type = object({
    primary_public_ip_id   = string
    secondary_public_ip_id = string
    listener_host          = string
    probe_path             = optional(string, "/health")
    probe_port             = optional(number, 443)
    dns_ttl                = optional(number, 30)
  })
  default = null

  validation {
    condition = var.gateway_origins == null ? true : try(
      alltrue([for id in [var.gateway_origins.primary_public_ip_id, var.gateway_origins.secondary_public_ip_id] :
        can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft[.]Network/publicIPAddresses/[^/]+$", id))
      ]) &&
      lower(var.gateway_origins.primary_public_ip_id) != lower(var.gateway_origins.secondary_public_ip_id) &&
      can(regex("^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?([.][A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$", var.gateway_origins.listener_host)) &&
      length(var.gateway_origins.listener_host) <= 253 &&
      can(regex("^/", var.gateway_origins.probe_path)) &&
      var.gateway_origins.probe_port >= 1 && var.gateway_origins.probe_port <= 65535 && floor(var.gateway_origins.probe_port) == var.gateway_origins.probe_port &&
      var.gateway_origins.dns_ttl >= 0 && var.gateway_origins.dns_ttl <= 2147483647 && floor(var.gateway_origins.dns_ttl) == var.gateway_origins.dns_ttl,
    false)
    error_message = "Use two distinct public IP resource IDs, a listener DNS hostname, an absolute probe path, a valid TCP port and a nonnegative DNS TTL."
  }
}

variable "location" {
  description = "Primary Azure region."
  type        = string
  default     = "eastus2"
}

variable "secondary_location" {
  description = "Secondary Azure region for geo-failover."
  type        = string
  default     = "westus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name used in resource naming."
  type        = string
  default     = "tm"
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

variable "app_service_sku" {
  description = "SKU for both demo App Service plans. Select S1 to register the apps as native Traffic Manager endpoints."
  type        = string
  default     = "B1"
  validation {
    condition     = contains(["B1", "S1"], var.app_service_sku)
    error_message = "Choose B1 (Basic) or S1 (Standard)."
  }
}

variable "routing_method" {
  description = "Traffic routing method (Priority, Weighted, Performance, Geographic, Subnet, MultiValue)."
  type        = string
  default     = "Priority"
}

variable "profile_name" {
  description = "Traffic Manager profile DNS label (must be globally unique)."
  type        = string
  default     = "tm-profile-dev-sandbox"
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
