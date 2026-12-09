# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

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

resource "azurerm_resource_group" "connectivity" {
  name     = local.resource_group_name
  location = local.location
  tags     = merge(local.common_tags, { Spoke = "connectivity" })
}

resource "azurerm_resource_group" "identity" {
  name     = local.resource_group_name
  location = local.location
  tags     = merge(local.common_tags, { Spoke = "identity" })
}

resource "azurerm_resource_group" "management" {
  name     = local.resource_group_name
  location = local.location
  tags     = merge(local.common_tags, { Spoke = "management" })
}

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

module "assignment_require_tags" {
  source  = "Azure/avm-ptn-policyassignment/azurerm"
  version = "0.2.2"

  name                 = "require-rg-tags"
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  description          = "Require tags on resource groups"
  display_name         = "Require tags on resource groups"
  enforce              = "DoNotEnforce"
  scope                = azurerm_management_group.workloads.id
  location             = local.location
  enable_telemetry     = var.enable_avm_telemetry
}
