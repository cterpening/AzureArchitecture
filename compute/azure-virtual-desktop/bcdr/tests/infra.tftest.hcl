mock_provider "azurerm" {}
variables {
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log-dr"
  desktop_group_id           = "00000000-0000-0000-0000-000000000010"
  domain_name                = "corp.example.test"
  domain_guid                = "00000000-0000-0000-0000-000000000011"
  private_file_zone_id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net"
  regions = {
    primary   = { location = "eastus2", resourceGroup = "rg-primary", storageAccount = "stprofileprimary123", subnetId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-primary/providers/Microsoft.Network/virtualNetworks/v1/subnets/pe" }
    secondary = { location = "centralus", resourceGroup = "rg-secondary", storageAccount = "stprofilesecondary123", subnetId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-secondary/providers/Microsoft.Network/virtualNetworks/v2/subnets/pe" }
  }
}
run "paired_desktops_and_files" {
  command = plan
  assert {
    condition = (
      length(azurerm_virtual_desktop_host_pool.regional) == 2 && length(azurerm_virtual_desktop_application_group.regional) == 2 &&
      length(azurerm_virtual_desktop_workspace_application_group_association.regional) == 2 && length(azurerm_private_endpoint.profiles) == 2 &&
      alltrue([for slot, share in azurerm_storage_share.profiles : share.name == "profiles" && share.enabled_protocol == "SMB" &&
        azurerm_storage_account.profile[slot].public_network_access == "Disabled" && azurerm_storage_account.profile[slot].azure_files_authentication[0].directory_type == "AADKERB" &&
        azurerm_role_assignment.profiles[slot].role_definition_name == "Storage File Data SMB Share Contributor"
      ])
    )
    error_message = "Expect two independent desktops and private, identity-authenticated SMB shares."
  }
}
run "reject_single_region" {
  command = plan
  variables {
    regions = {
      primary   = { location = "eastus2", resourceGroup = "primary", storageAccount = "stprofileprimary123", subnetId = "first" }
      secondary = { location = "eastus2", resourceGroup = "secondary", storageAccount = "stprofilesecondary123", subnetId = "second" }
    }
  }
  expect_failures = [var.regions]
}
