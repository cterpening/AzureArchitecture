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
