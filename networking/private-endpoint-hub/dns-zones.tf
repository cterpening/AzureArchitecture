# ---------------------------------------------------------------------------
# Private DNS Zones — one per service
# ---------------------------------------------------------------------------

resource "azurerm_private_dns_zone" "zones" {
  for_each            = local.private_dns_zones
  name                = each.value
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Link all DNS zones to the Hub VNet
# ---------------------------------------------------------------------------

resource "azurerm_private_dns_zone_virtual_network_link" "hub" {
  for_each              = azurerm_private_dns_zone.zones
  name                  = "link-hub-${replace(each.key, ".", "-")}"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = each.value.name
  virtual_network_id    = azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = local.common_tags
}

# ---------------------------------------------------------------------------
# Link spoke VNets to all DNS zones
# ---------------------------------------------------------------------------

resource "azurerm_private_dns_zone_virtual_network_link" "spokes" {
  for_each = {
    for pair in flatten([
      for zone_key, zone in azurerm_private_dns_zone.zones : [
        for i, spoke_id in var.spoke_vnet_ids : {
          key      = "${zone_key}-spoke-${i}"
          zone_key = zone_key
          zone     = zone
          spoke_id = spoke_id
        }
      ]
    ]) : pair.key => pair
  }
  name                  = "link-spoke-${replace(each.value.zone_key, ".", "-")}-${index(var.spoke_vnet_ids, each.value.spoke_id)}"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = each.value.zone.name
  virtual_network_id    = each.value.spoke_id
  registration_enabled  = false
  tags                  = local.common_tags
}
