variable "project_name" {
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Primary Azure region"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional resource name suffix"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner tag"
  type        = string
  default     = "Platform-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "Platform"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Must be 30-730."
  }
}

# Hub VNet
variable "hub_vnet_address_space" {
  description = "Hub VNet address space"
  type        = string
  default     = "10.0.0.0/16"
}

variable "pe_subnet_prefix" {
  description = "Private endpoint subnet prefix"
  type        = string
  default     = "10.0.1.0/24"
}

variable "dns_inbound_subnet_prefix" {
  description = "DNS resolver inbound endpoint subnet prefix"
  type        = string
  default     = "10.0.2.0/28"
}

variable "dns_outbound_subnet_prefix" {
  description = "DNS resolver outbound endpoint subnet prefix"
  type        = string
  default     = "10.0.3.0/28"
}

# Spoke VNet (for peering demo)
variable "spoke_vnet_ids" {
  description = "List of spoke VNet resource IDs to peer with hub"
  type        = list(string)
  default     = []
}

variable "enable_dns_resolver" {
  description = "Deploy Azure DNS Private Resolver for custom DNS forwarding"
  type        = bool
  default     = true
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
