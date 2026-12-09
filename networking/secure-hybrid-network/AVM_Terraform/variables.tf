variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "eastus"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "project_name" {
  description = "Project name used in resource naming"
  type        = string
  default     = "secure-hybrid"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# Virtual Network Configuration
variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "gateway_subnet_prefix" {
  description = "Address prefix for the Gateway subnet"
  type        = string
  default     = "10.0.0.0/27"
}

variable "firewall_subnet_prefix" {
  description = "Address prefix for the Azure Firewall subnet"
  type        = string
  default     = "10.0.255.0/26"
}

variable "dmz_subnet_prefix" {
  description = "Address prefix for the DMZ subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "internal_subnet_prefix" {
  description = "Address prefix for the internal subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "bastion_subnet_prefix" {
  description = "Address prefix for the Azure Bastion subnet"
  type        = string
  default     = "10.0.3.0/26"
}

# VPN Gateway Configuration
variable "vpn_gateway_sku" {
  description = "SKU for the VPN Gateway (VpnGw1, VpnGw2, VpnGw3, VpnGw1AZ, VpnGw2AZ, VpnGw3AZ)"
  type        = string
  default     = "VpnGw1"

  validation {
    condition     = contains(["VpnGw1", "VpnGw2", "VpnGw3", "VpnGw1AZ", "VpnGw2AZ", "VpnGw3AZ"], var.vpn_gateway_sku)
    error_message = "VPN Gateway SKU must be one of: VpnGw1, VpnGw2, VpnGw3, VpnGw1AZ, VpnGw2AZ, VpnGw3AZ."
  }
}

variable "vpn_gateway_generation" {
  description = "Generation of the VPN Gateway (Generation1 or Generation2)"
  type        = string
  default     = "Generation1"

  validation {
    condition     = contains(["Generation1", "Generation2"], var.vpn_gateway_generation)
    error_message = "VPN Gateway generation must be Generation1 or Generation2."
  }
}

variable "enable_active_active_vpn" {
  description = "Enable active-active configuration for VPN Gateway"
  type        = bool
  default     = false
}

variable "enable_bgp" {
  description = "Enable BGP for VPN Gateway"
  type        = bool
  default     = false
}

variable "bgp_asn" {
  description = "BGP ASN for VPN Gateway (if BGP is enabled)"
  type        = number
  default     = 65515
}

# On-Premises Configuration
variable "on_premises_gateway_ip" {
  description = "Public IP address of the on-premises VPN device"
  type        = string
}

variable "on_premises_address_space" {
  description = "Address space of the on-premises network"
  type        = list(string)
  default     = ["192.168.0.0/16"]
}

variable "vpn_shared_key" {
  description = "Shared key for VPN connection"
  type        = string
  sensitive   = true
}

# Azure Firewall Configuration
variable "firewall_sku_tier" {
  description = "SKU tier for Azure Firewall (Standard, Premium, Basic)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium", "Basic"], var.firewall_sku_tier)
    error_message = "Firewall SKU tier must be Standard, Premium, or Basic."
  }
}

variable "firewall_threat_intel_mode" {
  description = "Threat intelligence mode for Azure Firewall (Off, Alert, Deny)"
  type        = string
  default     = "Alert"

  validation {
    condition     = contains(["Off", "Alert", "Deny"], var.firewall_threat_intel_mode)
    error_message = "Threat intelligence mode must be Off, Alert, or Deny."
  }
}

variable "enable_firewall_dns_proxy" {
  description = "Enable DNS proxy on Azure Firewall"
  type        = bool
  default     = true
}

# Azure Bastion Configuration
variable "bastion_sku" {
  description = "SKU for Azure Bastion (Basic or Standard)"
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard"], var.bastion_sku)
    error_message = "Bastion SKU must be Basic or Standard."
  }
}

variable "enable_bastion" {
  description = "Enable Azure Bastion deployment"
  type        = bool
  default     = true
}

# DDoS Protection
variable "enable_ddos_protection" {
  description = "Enable DDoS Protection Standard"
  type        = bool
  default     = false
}

# Monitoring Configuration
variable "log_analytics_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30

  validation {
    condition     = var.log_analytics_retention_days >= 30 && var.log_analytics_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}

variable "enable_network_watcher" {
  description = "Enable Network Watcher"
  type        = bool
  default     = true
}

variable "enable_nsg_flow_logs" {
  description = "Keep existing legacy NSG flow logs during migration. Azure uses virtual network flow logs for new deployments."
  type        = bool
  default     = false
}

variable "enable_traffic_analytics" {
  description = "Enable Traffic Analytics"
  type        = bool
  default     = true
}

# Diagnostic Settings
variable "enable_diagnostic_settings" {
  description = "Enable diagnostic settings for all resources"
  type        = bool
  default     = true
}

variable "diagnostic_log_categories" {
  description = "List of log categories to enable for diagnostics"
  type        = list(string)
  default = [
    "GatewayDiagnosticLog",
    "TunnelDiagnosticLog",
    "RouteDiagnosticLog",
    "IKEDiagnosticLog",
    "P2SDiagnosticLog"
  ]
}

variable "diagnostic_metric_categories" {
  description = "List of metric categories to enable for diagnostics"
  type        = list(string)
  default = [
    "AllMetrics"
  ]
}
variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}
