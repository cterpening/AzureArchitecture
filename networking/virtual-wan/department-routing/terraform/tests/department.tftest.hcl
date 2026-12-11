mock_provider "azurerm" {}
variables {
  ssh_public_key = trimspace(file("../../../../scripts/fixtures/terraform-test.pub"))
}
run "two_department_paths" {
  command = plan
  assert {
    condition = (
      toset(keys(azurerm_virtual_hub_connection.nets)) == toset(["otTransit", "itTransit", "itA", "itB"]) &&
      length(azurerm_virtual_network_peering.transit) == 8 &&
      alltrue([for p in azurerm_virtual_network_peering.transit : p.allow_forwarded_traffic && p.allow_virtual_network_access]) &&
      alltrue([for n in ["otA", "otB"] :
        !azurerm_route_table.workloads[n].bgp_route_propagation_enabled &&
        toset([for r in azurerm_route_table.workloads[n].route : r.address_prefix]) == toset(["0.0.0.0/0", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]) &&
        alltrue([for r in azurerm_route_table.workloads[n].route : r.next_hop_in_ip_address == "10.16.240.4"])
      ]) &&
      alltrue([for n in ["itA", "itB"] :
        azurerm_route_table.workloads[n].bgp_route_propagation_enabled &&
        toset([for r in azurerm_route_table.workloads[n].route : r.address_prefix]) == toset(["0.0.0.0/0", "10.2.0.0/16"]) &&
        alltrue([for r in azurerm_route_table.workloads[n].route : r.next_hop_in_ip_address == "10.17.240.4"])
      ]) &&
      alltrue([for r in azurerm_virtual_hub_route_table_route.to_ot : toset(r.destinations) == toset(["10.1.0.0/16"])]) &&
      one(one(azurerm_virtual_hub_connection.nets["otTransit"].routing).static_vnet_route).next_hop_ip_address == "10.16.240.4" &&
      length(azurerm_express_route_gateway.branch) == 0
    )
    error_message = "The security department must inspect all external traffic and IT must inspect east-west/Internet while learning branch routes directly."
  }
  assert {
    condition = (
      length(azurerm_linux_virtual_machine.appliance) == 2 &&
      alltrue([for k, nic in azurerm_network_interface.appliance : nic.ip_forwarding_enabled && one(nic.ip_configuration).private_ip_address == local.appliances[k].appliance]) &&
      alltrue([for vm in azurerm_linux_virtual_machine.appliance : vm.custom_data == filebase64("../appliance.cloud-config")]) &&
      length(azurerm_subnet_nat_gateway_association.outbound) == 2
    )
    error_message = "Forwarding NICs and independently bootstrapped, privately addressed NVAs must handle both departments."
  }
}
run "attach_existing_branch" {
  command = plan
  variables {
    branch_peering_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/branch/peerings/AzurePrivatePeering"
  }
  assert {
    condition     = one(azurerm_express_route_connection.branch).express_route_circuit_peering_id == var.branch_peering_id && one(azurerm_express_route_gateway.branch).scale_units == 1
    error_message = "Enable a Virtual WAN ExpressRoute gateway and connect the original preprovisioned private peering."
  }
}
run "reject_nonprivate_peering" {
  command = plan
  variables { branch_peering_id = "MicrosoftPeering" }
  expect_failures = [var.branch_peering_id]
}
