terraform {
  required_version = ">= 1.12, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.58.0"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.9.1"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  prefix = "${var.project_name}-${var.environment}"
  tags = merge({
    Workload           = var.project_name
    Environment        = var.environment
    ManagedBy          = "Terraform"
    Owner              = "NetworkPlatform"
    CostCenter         = "Networking"
    DataClassification = "Internal"
  }, var.tags)
  peer = { hub = "spoke", spoke = "hub" }
  networks = { for index, role in ["hub", "spoke"] : role => {
    ipv4 = cidrsubnet(var.ipv4_cidr, 4, index)
    ipv6 = cidrsubnet(var.ipv6_cidr, 8, index)
  } }
  subnets = { for role, net in local.networks : role => {
    ipv4 = cidrsubnet(net.ipv4, 4, 0)
    ipv6 = cidrsubnet(net.ipv6, 8, 0)
  } }
  probes = { for role, subnet in local.subnets : role => {
    ipv4 = cidrhost(subnet.ipv4, 10)
    ipv6 = cidrhost(subnet.ipv6, 10)
  } if trimspace(var.probe_ssh_public_key) != "" }
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.prefix}"
  location = var.location
  tags     = local.tags
}

module "vnet_network" {
  source  = "Azure/avm-res-network-virtualnetwork/azurerm"
  version = "0.23.0"

  for_each         = local.networks
  name             = "vnet-${local.prefix}-${each.key}"
  location         = azurerm_resource_group.main.location
  tags             = local.tags
  parent_id        = azurerm_resource_group.main.id
  address_space    = [each.value.ipv4, each.value.ipv6]
  enable_telemetry = false
}

resource "azurerm_subnet" "workload" {
  for_each                        = local.subnets
  name                            = "snet-workload"
  resource_group_name             = azurerm_resource_group.main.name
  virtual_network_name            = module.vnet_network[each.key].name
  address_prefixes                = [each.value.ipv4, each.value.ipv6]
  default_outbound_access_enabled = false
}

resource "azurerm_network_security_group" "subnet" {
  for_each            = local.networks
  name                = "nsg-${local.prefix}-${each.key}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  dynamic "security_rule" {
    for_each = { ipv4 = 100, ipv6 = 110 }
    content {
      name                       = "allow-peer-ssh-${security_rule.key}"
      priority                   = security_rule.value
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "22"
      source_address_prefix      = local.subnets[local.peer[each.key]][security_rule.key]
      destination_address_prefix = local.subnets[each.key][security_rule.key]
    }
  }

  security_rule {
    name                       = "deny-other-inbound"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "workload" {
  for_each                  = local.subnets
  subnet_id                 = azurerm_subnet.workload[each.key].id
  network_security_group_id = azurerm_network_security_group.subnet[each.key].id
}

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                         = "hub-to-spoke"
  resource_group_name          = azurerm_resource_group.main.name
  virtual_network_name         = module.vnet_network["hub"].name
  remote_virtual_network_id    = module.vnet_network["spoke"].resource_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
  depends_on                   = [azurerm_subnet_network_security_group_association.workload]
}

resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                         = "spoke-to-hub"
  resource_group_name          = azurerm_resource_group.main.name
  virtual_network_name         = module.vnet_network["spoke"].name
  remote_virtual_network_id    = module.vnet_network["hub"].resource_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
  # Azure peering operations against the same VNet pair must be serialized.
  depends_on = [azurerm_virtual_network_peering.hub_to_spoke]
}
