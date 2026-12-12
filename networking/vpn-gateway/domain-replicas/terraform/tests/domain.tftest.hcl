mock_provider "azurerm" {}

variables {
  resource_group = "rg-directory"
  location       = "eastus2"
  subnet_id      = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/hybrid/subnets/directory"
  addresses      = ["10.40.2.10", "10.40.2.11"]
  forest_dns     = ["10.1.1.10"]
  admin_username = "dcsetup"
  admin_password = "Local-Test-Only-Password-832!"
  workspace_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-logs/providers/Microsoft.OperationalInsights/workspaces/dr"
  owner          = "directory-team"
  cost_center    = "CC-100"
  environment    = "test"
}
run "bootstrap_with_existing_dns" {
  command = plan
  assert {
    condition = (
      azurerm_windows_virtual_machine.dc["azdc1"].zone == "1" &&
      azurerm_windows_virtual_machine.dc["azdc2"].zone == "2" &&
      azurerm_managed_disk.directory["azdc1"].zone == "1" &&
      azurerm_virtual_machine_data_disk_attachment.directory["azdc2"].caching == "None" &&
      azurerm_network_interface.dc["azdc2"].ip_configuration[0].private_ip_address == var.addresses[1] &&
      azurerm_network_interface.dc["azdc1"].dns_servers == tolist(var.forest_dns)
    )
    error_message = "Check zonal placement, private addresses, persistent directory storage and bootstrap DNS."
  }
}
run "prefer_replicated_dns" {
  command = plan
  variables { serve_dns = true }
  assert {
    condition = (
      azurerm_network_interface.dc["azdc1"].dns_servers == tolist(["10.40.2.11", "10.40.2.10", "10.1.1.10"]) &&
      azurerm_network_interface.dc["azdc2"].dns_servers == tolist(["10.40.2.10", "10.40.2.11", "10.1.1.10"]) &&
      output.client_dns_servers == var.addresses
    )
    error_message = "Prefer each peer after replication and publish both distinct local resolvers."
  }
}
run "refuse_shared_address" {
  command = plan
  variables { addresses = ["10.40.2.10", "10.40.2.10"] }
  expect_failures = [var.addresses]
}
