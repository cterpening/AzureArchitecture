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
data "azurerm_subscription" "current" {}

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

# ---------------------------------------------------------------------------
# Management Groups (platform hierarchy)
# ---------------------------------------------------------------------------

resource "azurerm_management_group" "landing_zone" {
  name         = "mg-${var.project_name}-lz-${local.resource_suffix}"
  display_name = "${var.project_name} Landing Zone"
}

resource "azurerm_management_group" "platform" {
  name                       = "mg-${var.project_name}-platform-${local.resource_suffix}"
  display_name               = "${var.project_name} Platform"
  parent_management_group_id = azurerm_management_group.landing_zone.id
}

resource "azurerm_management_group" "workloads" {
  name                       = "mg-${var.project_name}-workloads-${local.resource_suffix}"
  display_name               = "${var.project_name} Workloads"
  parent_management_group_id = azurerm_management_group.landing_zone.id
}

# ---------------------------------------------------------------------------
# Resource Groups (connectivity hub + identity + management)
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "connectivity" {
  name     = "rg-${var.project_name}-connectivity-${local.resource_suffix}"
  location = var.location
  tags     = merge(local.common_tags, { Spoke = "connectivity" })
}

resource "azurerm_resource_group" "identity" {
  name     = "rg-${var.project_name}-identity-${local.resource_suffix}"
  location = var.location
  tags     = merge(local.common_tags, { Spoke = "identity" })
}

resource "azurerm_resource_group" "management" {
  name     = "rg-${var.project_name}-management-${local.resource_suffix}"
  location = var.location
  tags     = merge(local.common_tags, { Spoke = "management" })
}

# ---------------------------------------------------------------------------
# Log Analytics (management spoke)
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.management.name
  location            = azurerm_resource_group.management.location
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Hub VNet (connectivity spoke)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "hub" {
  name                = "vnet-hub-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  address_space       = [var.hub_vnet_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.gateway_subnet_cidr]
}

resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.connectivity.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.firewall_subnet_cidr]
}

# ---------------------------------------------------------------------------
# Azure Firewall (hub egress)
# ---------------------------------------------------------------------------

resource "azurerm_public_ip" "firewall" {
  name                = "pip-fw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_firewall" "main" {
  name                = "fw-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.connectivity.name
  location            = azurerm_resource_group.connectivity.location
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  tags                = local.common_tags

  ip_configuration {
    name                 = "ipconfig1"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }

}

# ---------------------------------------------------------------------------
# Azure Policy assignment (require tags on resource groups)
# ---------------------------------------------------------------------------

resource "azurerm_management_group_policy_assignment" "require_tags" {
  name                 = "require-rg-tags"
  management_group_id  = azurerm_management_group.workloads.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  description          = "Require tags on resource groups"
  display_name         = "Require tags on resource groups"
  enforce              = false
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "firewall_diag" {
  name                       = "diag-fw-${local.resource_suffix}"
  target_resource_id         = azurerm_firewall.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AzureFirewallApplicationRule"
  }

  enabled_log {
    category = "AzureFirewallNetworkRule"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "project_name" {
  type = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  type    = string
  default = "prod"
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

variable "log_retention_days" {
  type    = number
  default = 90
}

variable "owner" {
  type    = string
  default = "Platform-Team"
}

variable "cost_center" {
  type    = string
  default = "Platform"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "hub_vnet_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "gateway_subnet_cidr" {
  type    = string
  default = "10.0.0.0/27"
}

variable "firewall_subnet_cidr" {
  type    = string
  default = "10.0.1.0/26"
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "landing_zone_mg_id" {
  value = azurerm_management_group.landing_zone.id
}

output "platform_mg_id" {
  value = azurerm_management_group.platform.id
}

output "workloads_mg_id" {
  value = azurerm_management_group.workloads.id
}

output "hub_vnet_id" {
  value = azurerm_virtual_network.hub.id
}

output "firewall_private_ip" {
  value = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.main.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-enterprise-scale-landing-zone"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

