mock_provider "azurerm" {}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "time" {}
mock_provider "random" {}
override_resource {
  target          = azapi_resource.fsc_primary[0]
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-teamcenter/providers/Microsoft.NetApp/netAppAccounts/anf-fsc/capacityPools/fsc/volumes/cad-primary"
  }
}

variables {
  teamcenter_fsc = {
    resource_group = "rg-teamcenter", account = "anf-fsc", location = "eastus2", prefix = "cad",
    subnet_id      = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/plm/subnets/netapp",
    primary_zone   = "1", replica_zone = "2", primary_pool = "fsc", replica_pool = "drpool", quota_gib = 1024
  }
}

run "traditional_file_server" {
  command = plan
  variables { teamcenter_fsc = null }
  assert {
    condition     = length(azapi_resource.fsc_primary) == 0 && length(azapi_resource.fsc_replica) == 0
    error_message = "The original starter must omit the dedicated Teamcenter shares by default."
  }
}

run "fsc_and_recovery" {
  command = plan
  assert {
    condition = (
      azapi_resource.fsc_primary[0].body.zones[0] == "1" && azapi_resource.fsc_replica[0].body.zones[0] == "2" &&
      endswith(azapi_resource.fsc_primary[0].parent_id, "/capacityPools/fsc") && endswith(azapi_resource.fsc_replica[0].parent_id, "/capacityPools/drpool") &&
      alltrue([for v in [azapi_resource.fsc_primary[0], azapi_resource.fsc_replica[0]] :
        v.location == "eastus2" && v.body.properties.subnetId == var.teamcenter_fsc.subnet_id &&
        v.body.properties.securityStyle == "ntfs" && v.body.properties.smbEncryption &&
        toset(v.body.properties.protocolTypes) == toset(["CIFS"]) && v.body.properties.usageThreshold == 1024 * 1073741824 &&
        v.tags == tomap(local.tags)
      ]) &&
      azapi_resource.fsc_replica[0].body.properties.dataProtection.replication.remoteVolumeResourceId == azapi_resource.fsc_primary[0].id &&
      azapi_resource.fsc_replica[0].body.properties.dataProtection.replication.endpointType == "dst" &&
      azapi_resource.fsc_replica[0].body.properties.dataProtection.replication.replicationSchedule == "_10minutely"
    )
    error_message = "Bind the encrypted FSC shares and asynchronous replication to the selected pools and zones."
  }
}

run "reject_same_zone" {
  command = plan
  variables { teamcenter_fsc = merge(var.teamcenter_fsc, { replica_zone = "1" }) }
  expect_failures = [var.teamcenter_fsc]
}
