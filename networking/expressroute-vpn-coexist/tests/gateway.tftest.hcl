mock_provider "azurerm" {
}
mock_provider "random" {}

variables {
  shared_key = "4eQuw7T1YKA8JZm9_SDumoeiF99rvMb0Aa9!"
}

run "vpn_only" {
  command = plan

  assert {
    condition = (
      azurerm_virtual_network_gateway.vpn.sku == "VpnGw2AZ" &&
      length(azurerm_virtual_network_gateway.er) == 0 &&
      length(azurerm_public_ip.er_gw) == 0
    )
    error_message = "The default topology must create only the zone-capable VPN gateway."
  }
}

run "expressroute_enabled" {
  command = plan
  variables {
    enable_expressroute = true
  }

  assert {
    condition = (
      azurerm_virtual_network_gateway.er[0].sku == "ErGw1AZ" &&
      azurerm_virtual_network_gateway.er[0].type == "ExpressRoute" &&
      toset(azurerm_public_ip.er_gw[0].zones) == toset(["1", "2", "3"])
    )
    error_message = "ExpressRoute must use the zone-capable gateway and its own zone-redundant address."
  }
}
