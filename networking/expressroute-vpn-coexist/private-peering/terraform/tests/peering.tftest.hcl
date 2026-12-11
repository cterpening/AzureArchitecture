mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { location = "eastus2" }
  }
  mock_data "azurerm_virtual_network_gateway" {
    override_during = plan
    defaults = {
      type     = "ExpressRoute"
      location = "westus2"
      id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworkGateways/er-test"
    }
  }
  mock_resource "azurerm_express_route_circuit" {
    override_during = plan
    defaults = {
      id                                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/circuits/providers/Microsoft.Network/expressRouteCircuits/ckt-test"
      service_provider_provisioning_state = "Provisioned"
    }
  }
}

variables {
  resource_group_name        = "circuits"
  circuit_name               = "ckt-test"
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/logs/providers/Microsoft.OperationalInsights/workspaces/er-logs"
  service_provider_name      = "Test Provider"
  peering_location           = "Test Carrier Site"
  bandwidth_mbps             = 200
}

run "order_circuit" {
  command = plan
  assert {
    condition = (
      azurerm_express_route_circuit.main.bandwidth_in_mbps == 200 &&
      azurerm_express_route_circuit.main.service_provider_name == "Test Provider" &&
      azurerm_express_route_circuit.main.peering_location == "Test Carrier Site" &&
      one(azurerm_express_route_circuit.main.sku).family == "MeteredData" &&
      one(azurerm_monitor_diagnostic_setting.circuit.enabled_log).category == "PeeringRouteLog" &&
      azurerm_monitor_diagnostic_setting.circuit.target_resource_id == azurerm_express_route_circuit.main.id &&
      length(azurerm_express_route_circuit_peering.private) == 0 &&
      length(azurerm_virtual_network_gateway_connection.private) == 0
    )
    error_message = "Ordering the circuit must leave private BGP and VNet attachment until the carrier handoff."
  }
}

run "activate_private_peering" {
  command = plan
  variables {
    private_peering = {
      gateway_resource_group = "network"
      gateway_name           = "er-test"
      interface_cidr         = "172.20.10.8/29"
      vlan_id                = 211
      customer_asn           = 65012
    }
  }
  assert {
    condition = (
      azurerm_express_route_circuit_peering.private[0].peering_type == "AzurePrivatePeering" &&
      azurerm_express_route_circuit_peering.private[0].peer_asn == 65012 &&
      azurerm_express_route_circuit_peering.private[0].vlan_id == 211 &&
      azurerm_express_route_circuit_peering.private[0].primary_peer_address_prefix == "172.20.10.8/30" &&
      azurerm_express_route_circuit_peering.private[0].secondary_peer_address_prefix == "172.20.10.12/30" &&
      azurerm_virtual_network_gateway_connection.private[0].type == "ExpressRoute" &&
      azurerm_virtual_network_gateway_connection.private[0].location == "westus2" &&
      azurerm_virtual_network_gateway_connection.private[0].express_route_circuit_id == azurerm_express_route_circuit.main.id &&
      azurerm_virtual_network_gateway_connection.private[0].virtual_network_gateway_id == data.azurerm_virtual_network_gateway.existing[0].id
    )
    error_message = "Two BGP /30 links and the expected circuit must connect to the selected ExpressRoute gateway."
  }
}

run "reject_unprovisioned_carrier" {
  command = plan
  variables {
    private_peering = {
      gateway_resource_group = "network", gateway_name = "er-test"
      interface_cidr         = "172.20.10.8/29", vlan_id = 211, customer_asn = 65012
    }
  }
  override_resource {
    target          = azurerm_express_route_circuit.main
    override_during = plan
    values = {
      id                                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/circuits/providers/Microsoft.Network/expressRouteCircuits/ckt-test"
      service_provider_provisioning_state = "NotProvisioned"
    }
  }
  expect_failures = [azurerm_express_route_circuit_peering.private[0]]
}

run "reject_non_aligned_interface_block" {
  command = plan
  variables {
    private_peering = {
      gateway_resource_group = "network", gateway_name = "er-test"
      interface_cidr         = "172.20.10.10/29", vlan_id = 211, customer_asn = 65012
    }
  }
  expect_failures = [var.private_peering]
}
