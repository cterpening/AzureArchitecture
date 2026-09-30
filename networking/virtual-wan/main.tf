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
# Resource Group
# ---------------------------------------------------------------------------
resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# Virtual WAN + Hub
# ---------------------------------------------------------------------------
resource "azurerm_virtual_wan" "main" {
  name                = "vwan-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  type                = "Standard"
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_hub" "main" {
  name                = "vhub-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_wan_id      = azurerm_virtual_wan.main.id
  address_prefix      = var.hub_address_prefix
  tags                = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# VPN Gateway (always deployed)
# ---------------------------------------------------------------------------
resource "azurerm_vpn_gateway" "main" {
  name                = "vpngw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  tags                = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# ExpressRoute Gateway (optional)
# ---------------------------------------------------------------------------
resource "azurerm_express_route_gateway" "main" {
  count               = var.enable_expressroute_gateway ? 1 : 0
  name                = "ergw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  scale_units         = 1
  tags                = merge(local.common_tags, var.tags)
}

# ---------------------------------------------------------------------------
# Spoke VNets + Hub Connections
# ---------------------------------------------------------------------------
resource "azurerm_virtual_network" "spoke1" {
  name                = "vnet-spoke1-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke1_address_space]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_network" "spoke2" {
  name                = "vnet-spoke2-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke2_address_space]
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_virtual_hub_connection" "spoke1" {
  name                      = "conn-spoke1"
  virtual_hub_id            = azurerm_virtual_hub.main.id
  remote_virtual_network_id = azurerm_virtual_network.spoke1.id
}

resource "azurerm_virtual_hub_connection" "spoke2" {
  name                      = "conn-spoke2"
  virtual_hub_id            = azurerm_virtual_hub.main.id
  remote_virtual_network_id = azurerm_virtual_network.spoke2.id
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

resource "azurerm_monitor_diagnostic_setting" "hub" {
  name                       = "diag-vhub"
  target_resource_id         = azurerm_virtual_hub.main.id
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
  default     = "vwan"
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

variable "hub_address_prefix" {
  description = "Address prefix for the Virtual WAN hub (must be /23 or larger)"
  type        = string
  default     = "10.0.0.0/23"
}

variable "spoke1_address_space" {
  description = "Address space for spoke 1 VNet"
  type        = string
  default     = "10.1.0.0/16"
}

variable "spoke2_address_space" {
  description = "Address space for spoke 2 VNet"
  type        = string
  default     = "10.2.0.0/16"
}

variable "enable_expressroute_gateway" {
  description = "Deploy an ExpressRoute Gateway in the hub (requires Express Route circuit)"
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

output "virtual_wan_id" {
  value = azurerm_virtual_wan.main.id
}

output "virtual_hub_id" {
  value = azurerm_virtual_hub.main.id
}

output "vpn_gateway_id" {
  value = azurerm_vpn_gateway.main.id
}

output "spoke1_vnet_id" {
  value = azurerm_virtual_network.spoke1.id
}

output "spoke2_vnet_id" {
  value = azurerm_virtual_network.spoke2.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}
