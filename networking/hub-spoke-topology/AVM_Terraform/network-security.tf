resource "azurerm_network_security_group" "hub_shared_services" {
  name                = "${var.hub_vnet_name}-shared-nsg"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = var.tags
}

resource "azurerm_network_security_group" "spoke" {
  for_each            = local.spokes_by_name
  name                = "${each.value.vnet_name}-workload-nsg"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = merge(var.tags, each.value.tags)
}
