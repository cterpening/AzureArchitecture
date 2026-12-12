mock_provider "azurerm" {}
variables { regions = ["eastus2", "westus2"] }
run "two_landings_per_hub" {
  command = plan
  assert {
    condition     = length(azurerm_virtual_network.workload) == 8 && alltrue([for k, s in azurerm_subnet.workload : s.address_prefixes == tolist([cidrsubnet(local.spokes[k].prefix, 1, 0)]) && azurerm_virtual_network.workload[k].location == local.spokes[k].region]) && length(keys(output.spoke_ids)) == 8
    error_message = "Every workload VNet must own the expected region, subnet and address block."
  }
}
run "expanded_landing_zones" {
  command = plan
  variables { spokes_per_hub = 3 }
  assert {
    condition     = length(azurerm_virtual_network.workload) == 12 && length(distinct([for s in values(local.spokes) : s.prefix])) == 12
    error_message = "Support growth across all four hubs with unique address spaces."
  }
}
run "reject_empty_landing_zones" {
  command = plan
  variables { spokes_per_hub = 0 }
  expect_failures = [var.spokes_per_hub]
}
