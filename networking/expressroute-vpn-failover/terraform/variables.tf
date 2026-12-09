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
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
  }
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "hub_cidr" {
  description = "Hub VNet address space"
  type        = string
  default     = "10.0.0.0/22"
}

variable "gateway_subnet_cidr" {
  description = "GatewaySubnet CIDR (/27 minimum)"
  type        = string
  default     = "10.0.0.0/27"
}

variable "er_gateway_sku" {
  description = "ExpressRoute gateway SKU. AZ SKUs use zone-redundant public IP addresses."
  type        = string
  default     = "ErGw1AZ"

  validation {
    condition     = contains(["ErGw1AZ", "ErGw2AZ", "ErGw3AZ", "Standard", "HighPerformance", "UltraPerformance"], var.er_gateway_sku)
    error_message = "Choose one of ErGw1AZ, ErGw2AZ, ErGw3AZ, Standard, HighPerformance, UltraPerformance."
  }
}

variable "vpn_gateway_sku" {
  description = "Availability zone SKU for the route-based VPN gateway."
  type        = string
  default     = "VpnGw1AZ"

  validation {
    condition     = contains(["VpnGw1AZ", "VpnGw2AZ", "VpnGw3AZ", "VpnGw4AZ", "VpnGw5AZ"], var.vpn_gateway_sku)
    error_message = "Choose one of VpnGw1AZ, VpnGw2AZ, VpnGw3AZ, VpnGw4AZ, VpnGw5AZ."
  }
}

variable "vpn_bgp_asn" {
  description = "BGP ASN for the VPN gateway (65515 for Azure default)"
  type        = number
  default     = 65515
}
variable "tags" {
  type    = map(string)
  default = {}
}
