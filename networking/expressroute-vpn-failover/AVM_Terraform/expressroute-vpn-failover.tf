# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "hub" {
  name                = "vnet-${var.project_name}-hub-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.hub_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.gateway_subnet_cidr]
}

resource "azurerm_public_ip" "er_gateway" {
  name                = "pip-ergw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = endswith(var.er_gateway_sku, "AZ") ? ["1", "2", "3"] : null
  tags                = local.common_tags
}

resource "azurerm_public_ip" "vpn_gateway" {
  name                = "pip-vpngw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

module "gateway_expressroute" {
  source                    = "Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm//modules/virtual-network-gateway"
  version                   = "0.18.6"
  vpn_active_active_enabled = false

  name                                  = "ergw-${var.project_name}-${local.resource_suffix}"
  location                              = azurerm_resource_group.main.location
  tags                                  = local.common_tags
  parent_id                             = azurerm_resource_group.main.id
  subnet_creation_enabled               = false
  route_table_creation_enabled          = false
  hosted_on_behalf_of_public_ip_enabled = false
  ip_configurations = {
    ip0 = { name = "erGwIpConfig", private_ip_address_allocation = "Dynamic", public_ip = { creation_enabled = false, id = azurerm_public_ip.er_gateway.id } }
  }
  virtual_network_gateway_subnet_id = azurerm_subnet.gateway.id
  type                              = "ExpressRoute"
  sku                               = var.er_gateway_sku
  enable_telemetry                  = false
}

resource "azurerm_public_ip" "vpn_gateway_aa" {
  name                = "pip-vpngw-aa-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.common_tags
}

module "gateway_vpn" {
  source  = "Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm//modules/virtual-network-gateway"
  version = "0.18.6"

  name                                  = "vpngw-${var.project_name}-${local.resource_suffix}"
  location                              = azurerm_resource_group.main.location
  tags                                  = local.common_tags
  parent_id                             = azurerm_resource_group.main.id
  subnet_creation_enabled               = false
  route_table_creation_enabled          = false
  hosted_on_behalf_of_public_ip_enabled = false
  ip_configurations = {
    ip0 = { name = "vpnGwIpConfig", private_ip_address_allocation = "Dynamic", public_ip = { creation_enabled = false, id = azurerm_public_ip.vpn_gateway.id } }
    ip1 = { name = "vpnGwIpConfigAA", private_ip_address_allocation = "Dynamic", public_ip = { creation_enabled = false, id = azurerm_public_ip.vpn_gateway_aa.id } }
  }
  virtual_network_gateway_subnet_id = azurerm_subnet.gateway.id
  vpn_active_active_enabled         = true
  vpn_bgp_enabled                   = true
  vpn_bgp_settings = {
    asn = var.vpn_bgp_asn
  }
  type             = "Vpn"
  sku              = var.vpn_gateway_sku
  vpn_generation   = contains(["VpnGw4AZ", "VpnGw5AZ"], var.vpn_gateway_sku) ? "Generation2" : "Generation1"
  vpn_type         = "RouteBased"
  enable_telemetry = false
}
