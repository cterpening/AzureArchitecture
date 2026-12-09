# Virtual Network Peering between Hub and Spokes
# Hub to Spoke Peerings
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  for_each                     = local.spokes_by_name
  name                         = "peer-${var.hub_vnet_name}-to-${module.spoke[each.key].name}"
  resource_group_name          = azurerm_resource_group.network.name
  virtual_network_name         = module.hub.name
  remote_virtual_network_id    = module.spoke[each.key].resource_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = var.enable_gateway_transit

  # The AVM creates each VNet before its subnets. Finish subnet writes before peering.
  depends_on = [module.hub, module.spoke]
}

# Spoke to Hub Peerings
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  for_each                     = local.spokes_by_name
  name                         = "peer-${module.spoke[each.key].name}-to-${var.hub_vnet_name}"
  resource_group_name          = azurerm_resource_group.network.name
  virtual_network_name         = module.spoke[each.key].name
  remote_virtual_network_id    = module.hub.resource_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.allow_gateway_transit_to_spokes

  depends_on = [azurerm_virtual_network_peering.hub_to_spoke]
}
