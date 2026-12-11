mock_provider "azurerm" {}

variables {
  private_network = {
    subnet_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/hub/subnets/endpoints"
    file_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net"
    sync_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.afs.azure.net"
  }
}

override_resource {
  target          = azurerm_storage_account.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/stfilesyncdev" }
}

override_resource {
  target          = azurerm_storage_sync.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.StorageSync/storageSyncServices/storagesync-dev" }
}

run "prepare_routes" {
  command = plan
  assert {
    condition = (
      length(azurerm_private_endpoint.main) == 2 &&
      alltrue([for endpoint in azurerm_private_endpoint.main : endpoint.subnet_id == var.private_network.subnet_id]) &&
      one(azurerm_private_endpoint.main["file"].private_service_connection).private_connection_resource_id == azurerm_storage_account.main.id &&
      one(one(azurerm_private_endpoint.main["file"].private_service_connection).subresource_names) == "file" &&
      one(one(azurerm_private_endpoint.main["file"].private_dns_zone_group).private_dns_zone_ids) == var.private_network.file_zone_id &&
      one(azurerm_private_endpoint.main["sync"].private_service_connection).private_connection_resource_id == azurerm_storage_sync.main.id &&
      one(one(azurerm_private_endpoint.main["sync"].private_service_connection).subresource_names) == "Afs" &&
      one(one(azurerm_private_endpoint.main["sync"].private_dns_zone_group).private_dns_zone_ids) == var.private_network.sync_zone_id
    )
    error_message = "Each endpoint must target its service and use that service's DNS zone."
  }
  assert {
    condition     = azurerm_storage_sync.main.incoming_traffic_policy == "AllowAllTraffic" && one(azurerm_storage_account.main.network_rules).default_action == "Allow"
    error_message = "Private route preparation must retain existing access."
  }
}

run "restrict_client_access" {
  command = plan
  variables {
    private_network = {
      subnet_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/hub/subnets/endpoints"
      file_zone_id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net"
      sync_zone_id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.afs.azure.net"
      restrict_public_access = true
    }
  }
  assert {
    condition = (
      length(azurerm_private_endpoint.main) == 2 &&
      azurerm_storage_sync.main.incoming_traffic_policy == "AllowVirtualNetworksOnly" &&
      one(azurerm_storage_account.main.network_rules).default_action == "Deny" &&
      one(one(azurerm_storage_account.main.network_rules).bypass) == "AzureServices"
    )
    error_message = "Cutover must deny public clients while preserving both endpoints and trusted service access."
  }
}
