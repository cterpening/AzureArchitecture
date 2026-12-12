mock_provider "azurerm" {}
mock_provider "azapi" {}
override_resource {
  target          = azurerm_virtual_network.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-arodev/providers/Microsoft.Network/virtualNetworks/vnet-aro-dev" }
}
override_resource {
  target          = azurerm_subnet.master
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-arodev/providers/Microsoft.Network/virtualNetworks/vnet-aro-dev/subnets/snet-master" }
}
override_resource {
  target          = azurerm_subnet.worker
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-arodev/providers/Microsoft.Network/virtualNetworks/vnet-aro-dev/subnets/snet-worker" }
}
override_resource {
  target          = azurerm_route_table.finance
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-arodev/providers/Microsoft.Network/routeTables/rt-aro-dev-egress" }
}
variables {
  openshift_version               = "4.20.1"
  service_principal_client_id     = "00000000-0000-0000-0000-000000000001"
  service_principal_client_secret = "synthetic-only"
}
run "private_financial_cluster" {
  command = plan
  variables { financial_services = {
    hub_vnet_id          = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/virtualNetworks/platform", firewall_private_ip = "10.18.0.4"
    cluster_principal_id = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", aro_provider_principal_id = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
  } }
  assert {
    condition     = length(azurerm_role_assignment.finance_network) == 2 && alltrue([for role in azurerm_role_assignment.finance_network : role.scope == azurerm_virtual_network.main.id && role.role_definition_name == "Network Contributor"]) && azapi_resource.hub_to_spoke[0].parent_id == var.financial_services.hub_vnet_id && azurerm_virtual_network_peering.spoke_to_hub[0].remote_virtual_network_id == var.financial_services.hub_vnet_id
    error_message = "Scope both infrastructure service principals to the spoke and deploy both sides of the cross-subscription peering."
  }
  assert {
    condition     = length(azurerm_subnet_route_table_association.finance) == 2 && one(azurerm_route_table.finance[0].route).next_hop_in_ip_address == "10.18.0.4" && one(azurerm_route_table.finance[0].route).address_prefix == "0.0.0.0/0"
    error_message = "Route both ARO subnets to the hub firewall."
  }

  assert {
    condition     = azurerm_redhat_openshift_cluster.main.api_server_profile[0].visibility == "Private" && azurerm_redhat_openshift_cluster.main.ingress_profile[0].visibility == "Private" && azurerm_redhat_openshift_cluster.main.network_profile[0].outbound_type == "UserDefinedRouting" && azurerm_redhat_openshift_cluster.main.cluster_profile[0].fips_enabled
    error_message = "Use a private API, private ingress and FIPS-validated modules with controlled egress."
  }
}
run "reject_same_principal" {
  command = plan
  variables { financial_services = merge({
    hub_vnet_id          = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/virtualNetworks/platform", firewall_private_ip = "10.18.0.4"
    cluster_principal_id = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", aro_provider_principal_id = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
  }, { aro_provider_principal_id = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" }) }
  expect_failures = [var.financial_services]
}
