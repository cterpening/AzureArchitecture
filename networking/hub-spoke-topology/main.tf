terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  spokes_by_name = {
    for spoke in var.spokes : spoke.name => spoke
  }
}

resource "azurerm_resource_group" "network" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

resource "azurerm_virtual_network" "hub" {
  name                = var.hub_vnet_name
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [var.hub_address_space]
  tags                = var.tags
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.gateway_subnet_prefix]
}

resource "azurerm_subnet" "firewall" {
  count                = var.enable_firewall ? 1 : 0
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.azure_firewall_subnet_prefix]
}

resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.azure_bastion_subnet_prefix]
}

resource "azurerm_subnet" "shared_services" {
  name                 = "shared-services"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.shared_services_subnet_prefix]
}

resource "azurerm_network_security_group" "hub_shared_services" {
  name                = "${var.hub_vnet_name}-shared-nsg"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = var.tags
}

resource "azurerm_subnet_network_security_group_association" "hub_shared_services" {
  subnet_id                 = azurerm_subnet.shared_services.id
  network_security_group_id = azurerm_network_security_group.hub_shared_services.id
}

resource "azurerm_public_ip" "firewall" {
  count               = var.enable_firewall ? 1 : 0
  name                = "${var.firewall_name}-pip"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.firewall_zones
  tags                = var.tags
}

resource "azurerm_firewall" "hub" {
  count               = var.enable_firewall ? 1 : 0
  name                = var.firewall_name
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier
  zones               = var.firewall_zones
  tags                = var.tags

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.firewall[0].id
    public_ip_address_id = azurerm_public_ip.firewall[0].id
  }
}

resource "azurerm_virtual_network" "spoke" {
  for_each            = local.spokes_by_name
  name                = each.value.vnet_name
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [each.value.address_space]
  tags                = merge(var.tags, each.value.tags)
}

resource "azurerm_subnet" "spoke_workload" {
  for_each             = local.spokes_by_name
  name                 = each.value.subnet_name
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.spoke[each.key].name
  address_prefixes     = [each.value.subnet_prefix]
}

resource "azurerm_network_security_group" "spoke" {
  for_each            = local.spokes_by_name
  name                = "${each.value.vnet_name}-workload-nsg"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = merge(var.tags, each.value.tags)
}

resource "azurerm_subnet_network_security_group_association" "spoke" {
  for_each                  = local.spokes_by_name
  subnet_id                 = azurerm_subnet.spoke_workload[each.key].id
  network_security_group_id = azurerm_network_security_group.spoke[each.key].id
}

resource "azurerm_route_table" "spoke" {
  for_each                          = var.enable_firewall ? local.spokes_by_name : {}
  name                              = "${azurerm_virtual_network.spoke[each.key].name}-rt"
  location                          = azurerm_resource_group.network.location
  resource_group_name               = azurerm_resource_group.network.name
  bgp_route_propagation_enabled     = true
  tags                              = merge(var.tags, each.value.tags)

  route {
    name                   = "default-to-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.hub[0].ip_configuration[0].private_ip_address
  }
}

resource "azurerm_subnet_route_table_association" "spoke" {
  for_each       = var.enable_firewall ? local.spokes_by_name : {}
  subnet_id      = azurerm_subnet.spoke_workload[each.key].id
  route_table_id = azurerm_route_table.spoke[each.key].id
}

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  for_each                     = local.spokes_by_name
  name                         = "peer-${var.hub_vnet_name}-to-${azurerm_virtual_network.spoke[each.key].name}"
  resource_group_name          = azurerm_resource_group.network.name
  virtual_network_name         = azurerm_virtual_network.hub.name
  remote_virtual_network_id    = azurerm_virtual_network.spoke[each.key].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = var.enable_gateway_transit
}

resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  for_each                     = local.spokes_by_name
  name                         = "peer-${azurerm_virtual_network.spoke[each.key].name}-to-${var.hub_vnet_name}"
  resource_group_name          = azurerm_resource_group.network.name
  virtual_network_name         = azurerm_virtual_network.spoke[each.key].name
  remote_virtual_network_id    = azurerm_virtual_network.hub.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.allow_gateway_transit_to_spokes
}

resource "azurerm_management_lock" "resource_group" {
  count      = var.enable_resource_lock ? 1 : 0
  name       = "lock-network-topology"
  scope      = azurerm_resource_group.network.id
  lock_level = "CanNotDelete"
  notes      = "Protects hub-spoke networking resources from accidental deletion."
}