variable "project_name" {
  description = "Project name used for resource naming (lowercase alphanumeric, max 12 chars)"
  type        = string

  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric and at most 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional suffix for resource names. A random 6-char suffix is used when empty."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional tags merged onto every resource (merged with common_tags)"
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days"
  type        = number
  default     = 90

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "owner" {
  description = "Owner tag value (team or individual responsible for the workload)"
  type        = string
  default     = "Security-Team"
}

variable "cost_center" {
  description = "Cost center tag value for billing allocation"
  type        = string
  default     = "Security"
}

# ---------------------------------------------------------------------------
# Network configuration
# ---------------------------------------------------------------------------

variable "hub_vnet_address_space" {
  description = "Address space for the hub virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "firewall_subnet_prefix" {
  description = "Subnet prefix for AzureFirewallSubnet (must be /26 or larger)"
  type        = string
  default     = "10.0.1.0/26"
}

variable "firewall_mgmt_subnet_prefix" {
  description = "Subnet prefix for AzureFirewallManagementSubnet (required for Basic/Standard forced-tunneling; /26 or larger)"
  type        = string
  default     = "10.0.1.64/26"
}

variable "bastion_subnet_prefix" {
  description = "Subnet prefix for AzureBastionSubnet (must be /26 or larger)"
  type        = string
  default     = "10.0.2.0/26"
}

variable "workload_subnet_prefix" {
  description = "Subnet prefix for the workload subnet (general compute)"
  type        = string
  default     = "10.0.3.0/24"
}

variable "management_subnet_prefix" {
  description = "Subnet prefix for the management/jump subnet"
  type        = string
  default     = "10.0.4.0/24"
}

# ---------------------------------------------------------------------------
# Firewall configuration
# ---------------------------------------------------------------------------

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier (Basic, Standard, or Premium). Premium is required for IDPS and TLS inspection."
  type        = string
  default     = "Premium"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.firewall_sku_tier)
    error_message = "firewall_sku_tier must be Basic, Standard, or Premium."
  }
}

variable "firewall_availability_zones" {
  description = "Availability zones for Azure Firewall (empty list disables zone-redundancy)"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "enable_idps" {
  description = "Enable Intrusion Detection and Prevention System (IDPS) on the Firewall Policy. Requires Premium tier."
  type        = bool
  default     = true
}

variable "idps_mode" {
  description = "IDPS mode: Off, Alert, or Deny. Only applies when enable_idps = true."
  type        = string
  default     = "Alert"

  validation {
    condition     = contains(["Off", "Alert", "Deny"], var.idps_mode)
    error_message = "idps_mode must be Off, Alert, or Deny."
  }
}

variable "enable_tls_inspection" {
  description = "Enable TLS inspection on the Firewall Policy. Requires Premium tier and a CA certificate in Key Vault."
  type        = bool
  default     = false
}

variable "enable_dns_proxy" {
  description = "Enable DNS proxy on Azure Firewall (required to use FQDN in network rules)"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# DDoS Protection
# ---------------------------------------------------------------------------

variable "enable_ddos_protection" {
  description = "Enable Azure DDoS Network Protection plan (adds cost; recommended for production)"
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Azure Bastion
# ---------------------------------------------------------------------------

variable "enable_bastion" {
  description = "Deploy Azure Bastion for secure RDP/SSH access to VMs in the hub"
  type        = bool
  default     = true
}

variable "bastion_sku" {
  description = "Azure Bastion SKU (Basic or Standard)"
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard"], var.bastion_sku)
    error_message = "bastion_sku must be Basic or Standard."
  }
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "enable_legacy_nsg_flow_log" {
  description = "Keep an existing workload NSG flow log during migration to virtual network flow logs."
  type        = bool
  default     = false
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
