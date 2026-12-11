variable "spoke_connection" {
  description = "Optionally connect two named spokes directly or through the hub firewall. Firewall mode allows TCP/443 from the source workload subnet to the destination workload subnet."
  type = object({
    source      = string
    destination = string
    mode        = string
  })
  default = null
  validation {
    condition = var.spoke_connection == null ? true : (
      contains(["direct", "firewall"], var.spoke_connection.mode) &&
      var.spoke_connection.source != var.spoke_connection.destination
    )
    error_message = "Select two distinct spokes and mode direct or firewall."
  }
}

locals {
  participating_names = var.spoke_connection == null ? [] : [var.spoke_connection.source, var.spoke_connection.destination]
  participants        = [for name in local.participating_names : local.spokes_by_name[name] if contains(keys(local.spokes_by_name), name)]
  peers = length(local.participants) == 2 ? {
    (local.participants[0].name) = local.participants[1]
    (local.participants[1].name) = local.participants[0]
  } : {}
  direct_peering  = try(var.spoke_connection.mode == "direct", false)
  inspect_traffic = try(var.spoke_connection.mode == "firewall", false)
}

resource "azurerm_virtual_network_peering" "direct_outbound" {
  count                        = local.direct_peering && length(local.participants) == 2 ? 1 : 0
  name                         = "direct-to-${local.participants[1].name}"
  resource_group_name          = azurerm_resource_group.network.name
  virtual_network_name         = local.participants[0].vnet_name
  remote_virtual_network_id    = azurerm_virtual_network.spoke[local.participants[1].name].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  depends_on                   = [azurerm_virtual_network_peering.spoke_to_hub, azurerm_virtual_network_peering.hub_to_spoke]
}

resource "azurerm_virtual_network_peering" "direct_return" {
  count                        = local.direct_peering && length(local.participants) == 2 ? 1 : 0
  name                         = "direct-to-${local.participants[0].name}"
  resource_group_name          = azurerm_resource_group.network.name
  virtual_network_name         = local.participants[1].vnet_name
  remote_virtual_network_id    = azurerm_virtual_network.spoke[local.participants[0].name].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  depends_on                   = [azurerm_virtual_network_peering.direct_outbound]
}

resource "azurerm_firewall_network_rule_collection" "inter_spoke" {
  count               = local.inspect_traffic && length(local.participants) == 2 && var.enable_firewall ? 1 : 0
  name                = "inter-spoke-https"
  azure_firewall_name = azurerm_firewall.hub[0].name
  resource_group_name = azurerm_resource_group.network.name
  priority            = 200
  action              = "Allow"

  rule {
    name                  = "workload-https"
    source_addresses      = [local.participants[0].subnet_prefix]
    destination_addresses = [local.participants[1].subnet_prefix]
    destination_ports     = ["443"]
    protocols             = ["TCP"]
  }
}
