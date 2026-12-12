mock_provider "azurerm" {}
mock_provider "azapi" {}
override_data {
  target          = data.azapi_resource.server
  override_during = plan
  values          = { output = { properties = { virtualRouterIps = ["10.70.1.4", "10.70.1.5"] } } }
}
variables {
  region = merge(jsondecode(file("../region.example.json")), {
    sshPublicKey = trimspace(file("../../../../scripts/fixtures/terraform-test.pub"))
  })
}
run "regional_appliance_pair" {
  command = plan
  assert {
    condition = (
      length(azurerm_route_server_bgp_connection.edge) == 2 && length(azurerm_public_ip.underlay) == 2 &&
      azurerm_linux_virtual_machine.edge["primary"].zone != azurerm_linux_virtual_machine.edge["standby"].zone &&
      alltrue([for name, node in var.region.nodes : azurerm_network_interface.edge[name].ip_forwarding_enabled && azurerm_route_server_bgp_connection.edge[name].peer_ip == node.routerIp &&
        azurerm_route_server_bgp_connection.edge[name].route_server_id == var.region.routeServerId &&
      azurerm_route_server_bgp_connection.edge[name].peer_asn == var.region.asn && azurerm_monitor_diagnostic_setting.edge[name].log_analytics_workspace_id == var.region.workspaceId]) &&
      alltrue([for name, sg in azurerm_network_security_group.edge : contains([for rule in sg.security_rule : rule.name], "deny-other-inbound")]) &&
      length(azurerm_role_assignment.tunnel) == 2
    )
    error_message = "Two separately zoned routing VMs need forwarding NICs, bounded network rules and explicit Route Server peers."
  }
}
run "reserved_underlay" {
  command = plan
  variables {
    region = merge(jsondecode(file("../region.example.json")), {
      sshPublicKey = trimspace(file("../../../../scripts/fixtures/terraform-test.pub"))
      nodes = { for name, node in jsondecode(file("../region.example.json")).nodes : name => merge(node, {
        underlayIpId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/platform/providers/Microsoft.Network/publicIPAddresses/${name}"
      }) }
    })
  }
  assert {
    condition     = length(azurerm_public_ip.underlay) == 0 && alltrue([for name, node in var.region.nodes : one(azurerm_network_interface.edge[name].ip_configuration).public_ip_address_id == node.underlayIpId])
    error_message = "A two-region overlay must be able to bind the pre-reserved UDP endpoint at each edge."
  }
}
run "reject_two_primaries" {
  command = plan
  variables {
    region = merge(jsondecode(file("../region.example.json")), { nodes = { for name, node in jsondecode(file("../region.example.json")).nodes : name => merge(node, { standby = false }) } })
  }
  expect_failures = [var.region]
}
run "reject_default_prefix" {
  command = plan
  variables { region = merge(jsondecode(file("../region.example.json")), { remotePrefixes = ["0.0.0.0/0"] }) }
  expect_failures = [var.region]
}
