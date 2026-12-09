mock_provider "azurerm" {}
mock_provider "azapi" {}
mock_provider "time" {}
mock_provider "random" {}

override_resource {
  target          = azurerm_virtual_network.hub
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dns-dev/providers/Microsoft.Network/virtualNetworks/vnet-hub-dns-dev" }
}

override_resource {
  target          = azurerm_virtual_network.spoke
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dns-dev/providers/Microsoft.Network/virtualNetworks/vnet-spoke-dns-dev" }
}

run "default_zones_and_links" {
  command = plan

  assert {
    condition = (
      toset(keys(module.zone)) == toset([
        "privatelink.blob.core.windows.net", "privatelink.database.windows.net",
        "privatelink.vaultcore.azure.net", "privatelink.search.windows.net", "privatelink.azurecr.io"
      ]) &&
      alltrue([for zone in module.zone : keys(zone.virtual_network_link_outputs) == ["hub", "spoke"]]) &&
      keys(output.private_dns_zone_ids) == keys(module.zone) &&
      azurerm_virtual_network_peering.hub_to_spoke.allow_forwarded_traffic &&
      azurerm_virtual_network_peering.spoke_to_hub.allow_forwarded_traffic &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "Each of the five default zones needs hub and spoke links, both peerings and the optional workspace."
  }
}

run "custom_zone_without_workspace" {
  command = plan

  variables {
    private_dns_zones = ["internal.example", "internal.example"]
    enable_monitoring = false
    hub_address_space = "10.16.0.0/16"
  }

  assert {
    condition = (
      keys(output.private_dns_zone_ids) == ["internal.example"] &&
      keys(module.zone["internal.example"].virtual_network_link_outputs) == ["hub", "spoke"] &&
      contains(azurerm_virtual_network.hub.address_space, "10.16.0.0/16") &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Repeated Terraform inputs must resolve to one linked custom zone, even with monitoring off."
  }
}
