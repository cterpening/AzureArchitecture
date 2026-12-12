mock_provider "azurerm" {}
variables {
  regions                  = ["eastus2", "westus2"]
  workload_subscription_id = "00000000-0000-4000-8000-000000000002"
  ssh_public_key           = trimspace(file("../../../../scripts/fixtures/terraform-test.pub"))
  circuit_peerings = [{ primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-0-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-0-alternate/peerings/AzurePrivatePeering" },
    { primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-1-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-1-alternate/peerings/AzurePrivatePeering" },
    { primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-2-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-2-alternate/peerings/AzurePrivatePeering" },
  { primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-3-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-3-alternate/peerings/AzurePrivatePeering" }]
}
run "regional_hubs_and_open_bow_ties" {
  command = plan
  assert {
    condition     = azurerm_virtual_wan.wan.type == "Standard" && length(azurerm_virtual_hub.hubs) == 4 && length(azurerm_express_route_gateway.hubs) == 4 && alltrue([for k, h in azurerm_virtual_hub.hubs : h.location == local.hubs[k].region && h.address_prefix == local.hubs[k].prefix]) && length(azurerm_express_route_connection.circuits) == 8 && alltrue([for k, c in azurerm_express_route_connection.circuits : c.routing_weight == local.circuits[k].weight && c.express_route_circuit_peering_id == local.circuits[k].id])
    error_message = "Use two hubs per region and two dedicated weighted private peerings per hub."
  }
  assert {
    condition     = length(azurerm_virtual_hub_connection.workload) == 8 && alltrue([for c in azurerm_virtual_hub_connection.workload : startswith(c.remote_virtual_network_id, "/subscriptions/${var.workload_subscription_id}/resourceGroups/rg-largewan-workloads/") && c.internet_security_enabled && one(one(c.routing).propagated_route_table).labels == toset(["AllWorkloadSpokes", "AllSecuritySpokes"])]) && alltrue([for k, r in azurerm_virtual_hub_route_table_route.from_office : toset(r.destinations) == toset([local.hubs[k].aggregate])]) && alltrue([for r in azurerm_virtual_hub_route_table_route.from_workload : toset(r.destinations) == toset(["172.16.0.0/16", "0.0.0.0/0"])])
    error_message = "Keep branch and default routes hub-local and distribute workload-specific routes to workload and security tables."
  }
  assert {
    condition     = alltrue([for k, c in azurerm_virtual_hub_connection.security : !one(c.routing).static_vnet_propagate_static_routes_enabled && one(one(c.routing).static_vnet_route).next_hop_ip_address == one(azurerm_lb.inspection[k].frontend_ip_configuration).private_ip_address]) && alltrue([for k, ss in azurerm_linux_virtual_machine_scale_set.inspection : ss.instances == 2 && toset(ss.zones) == toset(["1", "2"]) && one(ss.identity).type == "SystemAssigned" && one(ss.network_interface).ip_forwarding_enabled && strcontains(base64decode(ss.custom_data), base64encode(replace(replace(file("${path.module}/../inspection.nft"), "\r\n", "\n"), "__WORKLOAD__", local.hubs[k].aggregate)))]) && alltrue([for r in azurerm_lb_rule.ha : r.protocol == "All" && r.floating_ip_enabled && r.frontend_port == 0]) && length(azurerm_monitor_diagnostic_setting.inspection) == 4
    error_message = "Program the exact local policy and routed HA-ports target on both zonal appliances and retain monitoring."
  }
}
run "grow_each_hub" {
  command = plan
  variables { spokes_per_hub = 3 }
  assert {
    condition     = length(azurerm_virtual_hub_connection.workload) == 12 && length(azurerm_virtual_hub.hubs) == 4 && length(distinct([for s in values(local.spokes) : s.prefix])) == 12
    error_message = "Adding spokes must keep the four-hub, eight-circuit topology and nonoverlapping address blocks."
  }
}
run "reject_shared_circuit" {
  command = plan
  variables { circuit_peerings = [{ primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-0-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-0-alternate/peerings/AzurePrivatePeering" },
    { primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-1-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-1-alternate/peerings/AzurePrivatePeering" },
    { primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-2-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-2-alternate/peerings/AzurePrivatePeering" },
  { primary = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-3-first/peerings/AzurePrivatePeering", backup = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/carrier/providers/Microsoft.Network/expressRouteCircuits/metro-0-alternate/peerings/AzurePrivatePeering" }] }
  expect_failures = [var.circuit_peerings]
}
run "reject_single_region" {
  command = plan
  variables { regions = ["eastus2", "eastus2"] }
  expect_failures = [var.regions]
}
run "reject_unusable_spoke_count" {
  command = plan
  variables { spokes_per_hub = 0 }
  expect_failures = [var.spokes_per_hub]
}
