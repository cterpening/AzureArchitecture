# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-vpngw-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.255.0/27"]
}

resource "azurerm_public_ip" "vpngw" {
  name                = "pip-vpngw-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.tags
}

module "gateway_main" {
  source  = "Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm//modules/virtual-network-gateway"
  version = "0.18.6"

  name                                  = "vpngw-${var.environment}"
  location                              = azurerm_resource_group.main.location
  tags                                  = local.tags
  parent_id                             = azurerm_resource_group.main.id
  subnet_creation_enabled               = false
  route_table_creation_enabled          = false
  hosted_on_behalf_of_public_ip_enabled = false
  ip_configurations = {
    ip0 = { name = "vnetGatewayConfig", private_ip_address_allocation = "Dynamic", public_ip = { creation_enabled = false, id = azurerm_public_ip.vpngw.id } }
  }
  virtual_network_gateway_subnet_id = azurerm_subnet.gateway.id
  vpn_active_active_enabled         = false
  vpn_bgp_enabled                   = false
  type                              = "Vpn"
  sku                               = "VpnGw1AZ"
  vpn_type                          = "RouteBased"
  enable_telemetry                  = false
}
