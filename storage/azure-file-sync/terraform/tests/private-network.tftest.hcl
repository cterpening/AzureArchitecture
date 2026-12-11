mock_provider "azurerm" {}

variables {
  private_network = {
    subnet_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/hub/subnets/endpoints"
    file_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net"
    sync_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.afs.azure.net"
    baseline = {
      public_network_access = "Enabled"
      default_action        = "Deny"
      bypass                = ["Logging", "AzureServices"]
      ip_rules              = ["203.0.113.10"]
      subnet_ids            = ["/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/client/subnets/allowed"]
      resource_access_rules = [{
        resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.StorageSync/storageSyncServices/storagesync-dev"
        tenant_id   = "00000000-0000-0000-0000-000000000002"
      }]
      incoming_traffic_policy = "AllowAllTraffic"
    }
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
    condition = (
      azurerm_storage_sync.main.incoming_traffic_policy == "AllowAllTraffic" &&
      azurerm_storage_account.main.public_network_access == "Enabled" &&
      one(azurerm_storage_account.main.network_rules).default_action == "Deny" &&
      one(azurerm_storage_account.main.network_rules).bypass == var.private_network.baseline.bypass &&
      one(azurerm_storage_account.main.network_rules).ip_rules == var.private_network.baseline.ip_rules &&
      one(azurerm_storage_account.main.network_rules).virtual_network_subnet_ids == var.private_network.baseline.subnet_ids &&
      one(one(azurerm_storage_account.main.network_rules).private_link_access).endpoint_resource_id == one(var.private_network.baseline.resource_access_rules).resource_id &&
      one(one(azurerm_storage_account.main.network_rules).private_link_access).endpoint_tenant_id == one(var.private_network.baseline.resource_access_rules).tenant_id
    )
    error_message = "Preparation and rollback must restore the declared deny policy, exceptions and sync ingress."
  }
}

run "restrict_client_access" {
  command = plan
  variables {
    private_network = merge(var.private_network, { restrict_public_access = true })
  }
  assert {
    condition = (
      length(azurerm_private_endpoint.main) == 2 &&
      azurerm_storage_sync.main.incoming_traffic_policy == "AllowVirtualNetworksOnly" &&
      one(azurerm_storage_account.main.network_rules).default_action == "Deny" &&
      length(one(azurerm_storage_account.main.network_rules).ip_rules) == 0 &&
      length(one(azurerm_storage_account.main.network_rules).virtual_network_subnet_ids) == 0 &&
      one(azurerm_storage_account.main.network_rules).bypass == var.private_network.baseline.bypass &&
      one(one(azurerm_storage_account.main.network_rules).private_link_access).endpoint_resource_id == one(var.private_network.baseline.resource_access_rules).resource_id
    )
    error_message = "Cutover must deny public clients while preserving both endpoints and trusted service access."
  }
}

run "existing_private_only" {
  command = plan
  variables {
    private_network = merge(var.private_network, {
      baseline = merge(var.private_network.baseline, {
        public_network_access   = "Disabled"
        incoming_traffic_policy = "AllowVirtualNetworksOnly"
        bypass                  = []
        ip_rules                = []
        subnet_ids              = []
        resource_access_rules   = []
      })
    })
  }
  assert {
    condition = (
      azurerm_storage_account.main.public_network_access == "Disabled" &&
      azurerm_storage_sync.main.incoming_traffic_policy == "AllowVirtualNetworksOnly" &&
      one(azurerm_storage_account.main.network_rules).default_action == "Deny" &&
      one(azurerm_storage_account.main.network_rules).bypass == toset(["None"])
    )
    error_message = "A private-only account must stay private without adding trusted service exceptions."
  }
}

run "public_baseline" {
  command = plan
  variables {
    private_network = merge(var.private_network, {
      baseline = merge(var.private_network.baseline, {
        default_action        = "Allow"
        ip_rules              = []
        subnet_ids            = []
        resource_access_rules = []
      })
    })
  }
  assert {
    condition = (
      azurerm_storage_account.main.public_network_access == "Enabled" &&
      one(azurerm_storage_account.main.network_rules).default_action == "Allow" &&
      azurerm_storage_sync.main.incoming_traffic_policy == "AllowAllTraffic"
    )
    error_message = "An explicitly open baseline must be reproducible on preparation and rollback."
  }
}

run "reject_null_baseline" {
  command = plan
  variables {
    private_network = merge(var.private_network, { baseline = null })
  }
  expect_failures = [var.private_network]
}
