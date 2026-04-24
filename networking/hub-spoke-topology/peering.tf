# Virtual Network Peering between Hub and Spokes
# Hub to Spoke Peerings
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

# Spoke to Hub Peerings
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