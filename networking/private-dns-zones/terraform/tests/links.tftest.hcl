mock_provider "azurerm" {}

run "hub_and_spoke_link_to_each_zone" {
  command = plan
  variables {
    private_dns_zones = ["a.example.org", "b.example.org"]
  }

  override_resource {
    target          = azurerm_private_dns_zone.zones["a.example.org"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/a.example.org" }
  }
  override_resource {
    target          = azurerm_private_dns_zone.zones["b.example.org"]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/b.example.org" }
  }
  assert {
    condition = alltrue([
      for name in var.private_dns_zones :
      azurerm_private_dns_zone_virtual_network_link.hub[name].private_dns_zone_id == azurerm_private_dns_zone.zones[name].id &&
      azurerm_private_dns_zone_virtual_network_link.spoke[name].private_dns_zone_id == azurerm_private_dns_zone.zones[name].id
    ])
    error_message = "Each zone must own both its hub and spoke links."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "The default configuration must include one monitoring workspace."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_monitoring = false
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling monitoring must omit the workspace."
  }
}
