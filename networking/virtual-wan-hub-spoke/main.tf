terraform {
  required_version = ">= 1.0"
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

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Virtual WAN
# ---------------------------------------------------------------------------

resource "azurerm_virtual_wan" "main" {
  name                           = "vwan-${var.project_name}-${local.resource_suffix}"
  resource_group_name            = azurerm_resource_group.main.name
  location                       = azurerm_resource_group.main.location
  type                           = "Standard"
  allow_branch_to_branch_traffic = true
  tags                           = local.common_tags
}

# ---------------------------------------------------------------------------
# Virtual WAN Hub (primary region)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_hub" "primary" {
  name                = "vhub-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_wan_id      = azurerm_virtual_wan.main.id
  address_prefix      = var.hub_address_prefix
  sku                 = "Standard"
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Spoke VNets
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "workload_a" {
  name                = "vnet-${var.project_name}-workloada-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke_a_cidr]
  tags                = local.common_tags
}

resource "azurerm_virtual_network" "workload_b" {
  name                = "vnet-${var.project_name}-workloadb-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.spoke_b_cidr]
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Hub VNet Connections (spoke peering)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_hub_connection" "workload_a" {
  name                      = "conn-workloada"
  virtual_hub_id            = azurerm_virtual_hub.primary.id
  remote_virtual_network_id = azurerm_virtual_network.workload_a.id

  routing {
    associated_route_table_id = azurerm_virtual_hub.primary.default_route_table_id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.primary.default_route_table_id]
      labels          = ["default"]
    }
  }
}

resource "azurerm_virtual_hub_connection" "workload_b" {
  name                      = "conn-workloadb"
  virtual_hub_id            = azurerm_virtual_hub.primary.id
  remote_virtual_network_id = azurerm_virtual_network.workload_b.id

  routing {
    associated_route_table_id = azurerm_virtual_hub.primary.default_route_table_id
    propagated_route_table {
      route_table_ids = [azurerm_virtual_hub.primary.default_route_table_id]
      labels          = ["default"]
    }
  }
}

# ---------------------------------------------------------------------------
# Azure Firewall in vWAN hub (optional — controls inter-spoke traffic)
# ---------------------------------------------------------------------------

resource "azurerm_public_ip" "firewall" {
  count               = var.deploy_firewall ? 1 : 0
  name                = "pip-fw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_firewall" "hub" {
  count               = var.deploy_firewall ? 1 : 0
  name                = "afw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "AZFW_Hub"
  sku_tier            = "Standard"
  virtual_hub {
    virtual_hub_id  = azurerm_virtual_hub.primary.id
    public_ip_count = 1
  }
  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 14 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 14 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_suffix" {
  type    = string
  default = ""
}

variable "hub_address_prefix" {
  description = "Address prefix for the Virtual WAN hub (/23 minimum)"
  type        = string
  default     = "10.0.0.0/23"
}

variable "spoke_a_cidr" {
  description = "Address space for workload-A spoke VNet"
  type        = string
  default     = "10.1.0.0/24"
}

variable "spoke_b_cidr" {
  description = "Address space for workload-B spoke VNet"
  type        = string
  default     = "10.2.0.0/24"
}

variable "deploy_firewall" {
  description = "Whether to deploy Azure Firewall in the vWAN hub"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Engineering"
}

variable "tags" {
  type    = map(string)
  default = {}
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
  value = azurerm_virtual_hub.primary.id
}

output "virtual_hub_name" {
  value = azurerm_virtual_hub.primary.name
}

output "spoke_a_vnet_id" {
  value = azurerm_virtual_network.workload_a.id
}

output "spoke_b_vnet_id" {
  value = azurerm_virtual_network.workload_b.id
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-virtual-wan-hub-spoke"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-virtual-wan-hub-spoke"
  target_resource_id         = azurerm_virtual_wan.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

