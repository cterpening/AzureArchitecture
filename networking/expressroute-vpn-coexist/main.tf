terraform {
  required_version = ">= 1.3.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  name_prefix = "${var.workload}-${var.environment}-${random_string.suffix.result}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

# ---------------------------------------------------------------------------
# Resource Group + VNet
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_address_space]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.gateway_subnet_prefix]
}

# ---------------------------------------------------------------------------
# ExpressRoute Gateway (optional)
# ---------------------------------------------------------------------------
resource "azurerm_public_ip" "er_gw" {
  count               = var.enable_expressroute ? 1 : 0
  name                = "pip-ergw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network_gateway" "er" {
  count               = var.enable_expressroute ? 1 : 0
  name                = "ergw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  type                = "ExpressRoute"
  sku                 = "Standard"
  tags                = merge(local.common_tags, var.tags)

  ip_configuration {
    name                          = "er-gw-ipconfig"
    public_ip_address_id          = azurerm_public_ip.er_gw[0].id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
  }
}

# ---------------------------------------------------------------------------
# VPN Gateway (always deployed — failover path)
# ---------------------------------------------------------------------------
resource "azurerm_public_ip" "vpn_gw" {
  name                = "pip-vpngw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network_gateway" "vpn" {
  name                = "vpngw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  type                = "Vpn"
  vpn_type            = "RouteBased"
  sku                 = "VpnGw2"
  tags                = merge(local.common_tags, var.tags)

  ip_configuration {
    name                          = "vpn-gw-ipconfig"
    public_ip_address_id          = azurerm_public_ip.vpn_gw.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
  }
}

# ---------------------------------------------------------------------------
# Local Network Gateway + VPN Connection
# ---------------------------------------------------------------------------
resource "azurerm_local_network_gateway" "onprem" {
  name                = "lng-onprem-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  gateway_address     = var.onprem_gateway_ip
  address_space       = [var.onprem_address_space]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network_gateway_connection" "vpn" {
  name                       = "conn-vpn-${local.name_prefix}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  type                       = "IPsec"
  virtual_network_gateway_id = azurerm_virtual_network_gateway.vpn.id
  local_network_gateway_id   = azurerm_local_network_gateway.onprem.id
  shared_key                 = var.shared_key
  tags                       = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# Managed Identity + Monitoring
# ---------------------------------------------------------------------------
resource "azurerm_user_assigned_identity" "main" {
  name                = "id-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_monitor_diagnostic_setting" "vpn_gw" {
  name                       = "diag-vpngw"
  target_resource_id         = azurerm_virtual_network_gateway.vpn.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------
variable "workload" {
  description = "Workload name for resource naming"
  type        = string
  default     = "er-vpn-coexist"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus"
}

variable "owner" {
  type    = string
  default = "network-team@example.com"
}

variable "cost_center" {
  type    = string
  default = "Networking"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "vnet_address_space" {
  description = "Address space for the hub VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "gateway_subnet_prefix" {
  description = "Address prefix for GatewaySubnet (must be /27 or larger)"
  type        = string
  default     = "10.0.255.224/27"
}

variable "onprem_address_space" {
  description = "On-premises network address space"
  type        = string
  default     = "192.168.0.0/16"
}

variable "onprem_gateway_ip" {
  description = "Public IP address of the on-premises VPN device"
  type        = string
  default     = "203.0.113.1"
}

variable "shared_key" {
  description = "Pre-shared key for the VPN connection"
  type        = string
  sensitive   = true
  default     = "changeme-use-keyvault"
}

variable "enable_expressroute" {
  description = "Deploy an ExpressRoute Gateway alongside the VPN Gateway"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Additional tags merged onto all resources"
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}

output "vpn_gateway_id" {
  value = azurerm_virtual_network_gateway.vpn.id
}

output "vpn_gateway_public_ip" {
  value = azurerm_public_ip.vpn_gw.ip_address
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
