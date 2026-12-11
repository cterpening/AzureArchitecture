# Plan-only tests use a mock provider; no Azure credentials or resource deployment.
mock_provider "azurerm" {}

variables {
  resource_group_name = "rg-hub-spoke-local-test"
}

run "two_spokes_with_firewall_and_monitoring" {
  command = plan

  assert {
    condition     = length(azurerm_virtual_network.spoke) == 2 && length(azurerm_virtual_network_peering.hub_to_spoke) == 2 && length(azurerm_virtual_network_peering.spoke_to_hub) == 2
    error_message = "Default topology must have two spokes and peering in both directions."
  }

  assert {
    condition     = length(azurerm_firewall.hub) == 1 && length(azurerm_route_table.spoke) == 2
    error_message = "The default firewall must have one route table per spoke."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1 && length(azurerm_monitor_diagnostic_setting.hub) == 1 && length(azurerm_monitor_diagnostic_setting.main) == 1
    error_message = "Default monitoring must create one workspace with both hub and firewall diagnostics."
  }
}

run "firewall_disabled_keeps_hub_diagnostics" {
  command = plan

  variables {
    enable_firewall = false
  }

  assert {
    condition     = length(azurerm_firewall.hub) == 0 && length(azurerm_public_ip.firewall) == 0 && length(azurerm_route_table.spoke) == 0
    error_message = "A no-firewall deployment must not create firewall, public IP, or spoke route-table resources."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_monitor_diagnostic_setting.hub) == 1
    error_message = "Hub diagnostics should not depend on a firewall."
  }
}

run "monitoring_disabled_does_not_disable_firewall" {
  command = plan

  variables {
    enable_monitoring = false
  }

  assert {
    condition     = length(azurerm_firewall.hub) == 1 && length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.hub) == 0 && length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Disabling monitoring must omit workspace and diagnostics without removing the firewall."
  }
}

run "named_spokes_direct" {
  command = plan
  variables {
    enable_firewall  = false
    spoke_connection = { source = "app1", destination = "app2", mode = "direct" }
  }
  assert {
    condition = (
      one(azurerm_virtual_network_peering.direct_outbound).name == "direct-to-app2" &&
      one(azurerm_virtual_network_peering.direct_return).name == "direct-to-app1" &&
      alltrue([for p in concat(azurerm_virtual_network_peering.direct_outbound, azurerm_virtual_network_peering.direct_return) : p.allow_virtual_network_access && !p.allow_forwarded_traffic]) &&
      length(azurerm_firewall_network_rule_collection.inter_spoke) == 0
    )
    error_message = "Direct mode must peer only the named spokes in both directions without a transit appliance."
  }
}

run "named_spokes_inspected" {
  command = plan
  variables {
    spoke_connection = { source = "app1", destination = "app2", mode = "firewall" }
  }
  override_resource {
    target          = azurerm_firewall.hub[0]
    override_during = plan
    values = {
      id               = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/azureFirewalls/hub"
      ip_configuration = { private_ip_address = "10.0.1.4" }
    }
  }
  assert {
    condition = (
      length(azurerm_virtual_network_peering.direct_outbound) == 0 && length(azurerm_virtual_network_peering.direct_return) == 0 &&
      alltrue([for name, rt in azurerm_route_table.spoke : length([
        for r in rt.route : r if r.name == "inspect-to-${name == "app1" ? "app2" : "app1"}" &&
        r.address_prefix == (name == "app1" ? "10.2.0.0/16" : "10.1.0.0/16") &&
        r.next_hop_type == "VirtualAppliance" && r.next_hop_in_ip_address == "10.0.1.4"
      ]) == 1]) &&
      one(azurerm_firewall_network_rule_collection.inter_spoke).action == "Allow" &&
      one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).source_addresses == tolist(["10.1.1.0/24"]) &&
      one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).destination_addresses == tolist(["10.2.1.0/24"]) &&
      toset(one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).protocols) == toset(["TCP"]) &&
      toset(one(one(azurerm_firewall_network_rule_collection.inter_spoke).rule).destination_ports) == toset(["443"])
    )
    error_message = "Inspected mode requires two specific appliance routes and a directional TCP/443 firewall permission."
  }
}

run "reject_inspection_without_firewall" {
  command = plan
  variables {
    enable_firewall  = false
    spoke_connection = { source = "app1", destination = "app2", mode = "firewall" }
  }
  expect_failures = [azurerm_resource_group.network]
}
