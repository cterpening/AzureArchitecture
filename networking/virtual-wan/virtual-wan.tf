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

resource "azurerm_vpn_gateway" "main" {
  name                = "vpngw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_express_route_gateway" "main" {
  count               = var.enable_expressroute_gateway ? 1 : 0
  name                = "ergw-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_hub_id      = azurerm_virtual_hub.main.id
  scale_units         = 1
  tags                = merge(local.common_tags, var.tags)
}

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