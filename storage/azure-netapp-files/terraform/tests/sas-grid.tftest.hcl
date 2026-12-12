mock_provider "azurerm" {}
mock_provider "azapi" {}
run "sasdata_profile" {
  command = plan
  variables {
    workload        = "sasgrid"
    service_level   = "Ultra"
    pool_size_tib   = 4
    volume_size_gb  = 2048
    producer_export = { client_cidr = "10.10.2.0/28", bootstrap_root = false }
  }
  assert {
    condition = (
      azurerm_netapp_pool.main.size_in_tb == 4 && azurerm_netapp_pool.main.service_level == "Ultra" &&
      azurerm_netapp_volume.main.storage_quota_in_gb == 2048 && contains(azurerm_netapp_volume.main.protocols, "NFSv3") &&
      one(azurerm_netapp_volume.main.export_policy_rule).allowed_clients == toset(["10.10.2.0/28"]) &&
      one(azurerm_netapp_volume.main.export_policy_rule).unix_read_write &&
      !one(azurerm_netapp_volume.main.export_policy_rule).root_access_enabled
    )
    error_message = "SASDATA must be writable only from the restricted worker subnet with root squashed at the NFSv3 export."
  }
}
