variable "resource_group_name" {
  description = "Name of the resource group for the hub-spoke topology"
  type        = string
}

variable "location" {
  description = "Azure region for all networking resources"
  type        = string
  default     = "eastus"
}

variable "hub_vnet_name" {
  description = "Name of the hub virtual network"
  type        = string
  default     = "vnet-hub-prod"
}

variable "hub_address_space" {
  description = "Address space for the hub virtual network"
  type        = string
  default     = "10.0.0.0/16"
}

variable "gateway_subnet_prefix" {
  description = "Address prefix for GatewaySubnet"
  type        = string
  default     = "10.0.0.0/24"
}

variable "azure_firewall_subnet_prefix" {
  description = "Address prefix for AzureFirewallSubnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "azure_bastion_subnet_prefix" {
  description = "Address prefix for AzureBastionSubnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "shared_services_subnet_prefix" {
  description = "Address prefix for shared services subnet in the hub"
  type        = string
  default     = "10.0.10.0/24"
}

variable "enable_firewall" {
  description = "Deploy Azure Firewall and route spoke egress through it"
  type        = bool
  default     = true
}

variable "firewall_name" {
  description = "Name of the Azure Firewall resource"
  type        = string
  default     = "afw-hub-prod"
}

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.firewall_sku_tier)
    error_message = "Firewall SKU tier must be Standard or Premium."
  }
}

variable "firewall_zones" {
  description = "Availability zones for Azure Firewall and its public IP"
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "enable_gateway_transit" {
  description = "Allow the hub peering to advertise gateway transit to spokes"
  type        = bool
  default     = false
}

variable "allow_gateway_transit_to_spokes" {
  description = "Allow spokes to use remote gateways from the hub"
  type        = bool
  default     = false
}

variable "enable_resource_lock" {
  description = "Apply a CanNotDelete management lock to the resource group"
  type        = bool
  default     = false
}

variable "spokes" {
  description = "List of spoke network definitions"
  type = list(object({
    name          = string
    vnet_name     = string
    address_space = string
    subnet_name   = string
    subnet_prefix = string
    tags          = optional(map(string), {})
  }))

  default = [
    {
      name          = "app1"
      vnet_name     = "vnet-spoke-app1-prod"
      address_space = "10.1.0.0/16"
      subnet_name   = "workload"
      subnet_prefix = "10.1.1.0/24"
      tags = {
        Workload = "App1"
      }
    },
    {
      name          = "app2"
      vnet_name     = "vnet-spoke-app2-prod"
      address_space = "10.2.0.0/16"
      subnet_name   = "workload"
      subnet_prefix = "10.2.1.0/24"
      tags = {
        Workload = "App2"
      }
    }
  ]

  validation {
    condition     = length(var.spokes) > 0
    error_message = "At least one spoke definition must be provided."
  }
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Environment        = "Production"
    Workload           = "HubSpokeNetwork"
    ManagedBy          = "Terraform"
    Pattern            = "Hub-Spoke-Topology"
    CostCenter         = "Networking"
    Owner              = "Platform-Team"
    DataClassification = "Internal"
  }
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

variable "enable_avm_telemetry" {
  description = "Enable Azure Verified Modules usage telemetry for the virtual networks and subnets."
  type        = bool
  default     = false
}
