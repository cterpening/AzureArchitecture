# Azure Firewall Resources
# Public IP for Azure Firewall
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

# Azure Firewall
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
    subnet_id            = module.hub.subnets["firewall"].resource_id
    public_ip_address_id = azurerm_public_ip.firewall[0].id
  }
}
resource "azurerm_route_table" "spoke" {
  for_each                      = var.enable_firewall ? local.spokes_by_name : {}
  name                          = "${each.value.vnet_name}-rt"
  location                      = azurerm_resource_group.network.location
  resource_group_name           = azurerm_resource_group.network.name
  bgp_route_propagation_enabled = true
  tags                          = merge(var.tags, each.value.tags)

  route {
    name                   = "default-to-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.hub[0].ip_configuration[0].private_ip_address
  }
  dynamic "route" {
    for_each = local.inspect_traffic && contains(keys(local.peers), each.key) ? [local.peers[each.key]] : []
    content {
      name                   = "inspect-to-${route.value.name}"
      address_prefix         = route.value.address_space
      next_hop_type          = "VirtualAppliance"
      next_hop_in_ip_address = azurerm_firewall.hub[0].ip_configuration[0].private_ip_address
    }
  }
}
