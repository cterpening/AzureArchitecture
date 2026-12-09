mock_provider "azurerm" {
}
mock_provider "random" {}

variables {
  project_name = "audit"
}

run "active_active_bgp" {
  command = plan

  assert {
    condition = (
      azurerm_virtual_network_gateway.expressroute.sku == "ErGw1AZ" &&
      azurerm_virtual_network_gateway.vpn.sku == "VpnGw1AZ" &&
      azurerm_virtual_network_gateway.vpn.active_active &&
      azurerm_virtual_network_gateway.vpn.bgp_enabled &&
      length(azurerm_virtual_network_gateway.vpn.ip_configuration) == 2 &&
      one(azurerm_virtual_network_gateway.vpn.bgp_settings).asn == 65515
    )
    error_message = "Failover requires dual VPN public IPs, BGP and separate ExpressRoute and VPN gateways."
  }
}

run "scaled_failover" {
  command = plan
  variables {
    vpn_gateway_sku = "VpnGw4AZ"
    er_gateway_sku  = "ErGw2AZ"
    vpn_bgp_asn     = 65001
  }

  assert {
    condition = (
      azurerm_virtual_network_gateway.vpn.generation == "Generation2" &&
      azurerm_virtual_network_gateway.vpn.sku == "VpnGw4AZ" &&
      azurerm_virtual_network_gateway.expressroute.sku == "ErGw2AZ" &&
      one(azurerm_virtual_network_gateway.vpn.bgp_settings).asn == 65001
    )
    error_message = "The larger gateways must retain the selected BGP ASN and use a supported generation."
  }
}
