# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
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

resource "azurerm_public_ip" "er_gw" {
  count               = var.enable_expressroute ? 1 : 0
  name                = "pip-ergw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = merge(local.common_tags, var.tags)
}

module "gateway_er" {
  source                    = "Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm//modules/virtual-network-gateway"
  version                   = "0.18.6"
  vpn_active_active_enabled = false

  count                                 = var.enable_expressroute ? 1 : 0
  name                                  = "ergw-${local.name_prefix}"
  location                              = azurerm_resource_group.main.location
  tags                                  = merge(local.common_tags, var.tags)
  parent_id                             = azurerm_resource_group.main.id
  subnet_creation_enabled               = false
  route_table_creation_enabled          = false
  hosted_on_behalf_of_public_ip_enabled = false
  ip_configurations = {
    ip0 = { name = "er-gw-ipconfig", private_ip_address_allocation = "Dynamic", public_ip = { creation_enabled = false, id = azurerm_public_ip.er_gw[0].id } }
  }
  virtual_network_gateway_subnet_id = azurerm_subnet.gateway.id
  type                              = "ExpressRoute"
  sku                               = "ErGw1AZ"
  enable_telemetry                  = false
}

resource "azurerm_public_ip" "vpn_gw" {
  name                = "pip-vpngw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = merge(local.common_tags, var.tags)
}

module "gateway_vpn" {
  source                    = "Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm//modules/virtual-network-gateway"
  version                   = "0.18.6"
  vpn_active_active_enabled = false

  name                                  = "vpngw-${local.name_prefix}"
  location                              = azurerm_resource_group.main.location
  tags                                  = merge(local.common_tags, var.tags)
  parent_id                             = azurerm_resource_group.main.id
  subnet_creation_enabled               = false
  route_table_creation_enabled          = false
  hosted_on_behalf_of_public_ip_enabled = false
  ip_configurations = {
    ip0 = { name = "vpn-gw-ipconfig", private_ip_address_allocation = "Dynamic", public_ip = { creation_enabled = false, id = azurerm_public_ip.vpn_gw.id } }
  }
  virtual_network_gateway_subnet_id = azurerm_subnet.gateway.id
  type                              = "Vpn"
  sku                               = "VpnGw2AZ"
  vpn_type                          = "RouteBased"
  enable_telemetry                  = false
}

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
  virtual_network_gateway_id = module.gateway_vpn.virtual_network_gateway.id
  local_network_gateway_id   = azurerm_local_network_gateway.onprem.id
  shared_key                 = var.shared_key
  tags                       = merge(local.common_tags, var.tags)
}
