# Spoke Virtual Networks and Associated Resources
# Spoke Virtual Networks
resource "azurerm_virtual_network" "spoke" {
  for_each            = local.spokes_by_name
  name                = each.value.vnet_name
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [each.value.address_space]
  tags                = merge(var.tags, each.value.tags)
}

# Spoke Workload Subnets
resource "azurerm_subnet" "spoke_workload" {
  for_each             = local.spokes_by_name
  name                 = each.value.subnet_name
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.spoke[each.key].name
  address_prefixes     = [each.value.subnet_prefix]
}

# Network Security Groups for Spokes
resource "azurerm_network_security_group" "spoke" {
  for_each            = local.spokes_by_name
  name                = "${each.value.vnet_name}-workload-nsg"
  location            = azurerm_resource_group.network.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = merge(var.tags, each.value.tags)
}

# Associate NSGs with Spoke Subnets
resource "azurerm_subnet_network_security_group_association" "spoke" {
  for_each                  = local.spokes_by_name
  subnet_id                 = azurerm_subnet.spoke_workload[each.key].id
  network_security_group_id = azurerm_network_security_group.spoke[each.key].id
}

# Route Tables for Spokes (when firewall is enabled)
resource "azurerm_route_table" "spoke" {
  for_each                      = var.enable_firewall ? local.spokes_by_name : {}
  name                          = "${azurerm_virtual_network.spoke[each.key].name}-rt"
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

# Associate Route Tables with Spoke Subnets
resource "azurerm_subnet_route_table_association" "spoke" {
  for_each       = var.enable_firewall ? local.spokes_by_name : {}
  subnet_id      = azurerm_subnet.spoke_workload[each.key].id
  route_table_id = azurerm_route_table.spoke[each.key].id
}
