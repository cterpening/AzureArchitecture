mock_provider "azurerm" {}
mock_provider "azapi" {}

override_resource {
  target          = azurerm_netapp_volume.fsc_primary[0]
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
    condition     = length(azurerm_netapp_volume.fsc_primary) == 0 && length(azurerm_netapp_volume.fsc_replica) == 0
    error_message = "The original starter must omit the dedicated Teamcenter shares by default."
  }
}

run "fsc_and_recovery" {
  command = plan
  assert {
    condition = (
      azurerm_netapp_volume.fsc_primary[0].zone == "1" && azurerm_netapp_volume.fsc_replica[0].zone == "2" &&
      azurerm_netapp_volume.fsc_primary[0].pool_name == "fsc" && azurerm_netapp_volume.fsc_replica[0].pool_name == "drpool" &&
      alltrue([for v in [azurerm_netapp_volume.fsc_primary[0], azurerm_netapp_volume.fsc_replica[0]] :
        v.location == "eastus2" && v.subnet_id == var.teamcenter_fsc.subnet_id && v.security_style == "ntfs" &&
        v.smb3_protocol_encryption_enabled && toset(v.protocols) == toset(["CIFS"]) && v.storage_quota_in_gb == 1024 &&
        v.tags == tomap(local.tags)
      ]) &&
      one(azurerm_netapp_volume.fsc_replica[0].data_protection_replication).remote_volume_resource_id == azurerm_netapp_volume.fsc_primary[0].id &&
      one(azurerm_netapp_volume.fsc_replica[0].data_protection_replication).endpoint_type == "dst" &&
      one(azurerm_netapp_volume.fsc_replica[0].data_protection_replication).replication_frequency == "10minutes"
    )
    error_message = "Bind the encrypted FSC shares and asynchronous replication to the selected pools and zones."
  }
}

run "reject_same_zone" {
  command = plan
  variables { teamcenter_fsc = merge(var.teamcenter_fsc, { replica_zone = "1" }) }
  expect_failures = [var.teamcenter_fsc]
}
