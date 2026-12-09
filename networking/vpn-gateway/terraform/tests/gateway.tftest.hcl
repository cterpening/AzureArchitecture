mock_provider "azurerm" {
}

run "zone_redundant_vpn" {
  command = plan

  assert {
    condition = (
      azurerm_virtual_network_gateway.main.sku == "VpnGw1AZ" &&
      azurerm_virtual_network_gateway.main.vpn_type == "RouteBased" &&
      !azurerm_virtual_network_gateway.main.active_active &&
      !azurerm_virtual_network_gateway.main.bgp_enabled &&
      toset(azurerm_public_ip.vpngw.zones) == toset(["1", "2", "3"])
    )
    error_message = "The route-based VPN needs a zone-redundant public IP and its original routing mode."
  }
}
