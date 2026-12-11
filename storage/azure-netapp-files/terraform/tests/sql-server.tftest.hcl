mock_provider "azurerm" {}
mock_provider "azapi" {}

variables {
  sql_server_layout = {
    resource_group = "rg-sql-storage"
    account        = "anf-sql"
    pool           = "premium"
    location       = "eastus2"
    zone           = "1"
    subnet_id      = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/database/subnets/anf"
    prefix         = "ledger"
    data_gib       = 512
    log_gib        = 128
  }
}

run "baseline_without_sql" {
  command = plan
  variables { sql_server_layout = null }
  assert {
    condition     = length(azurerm_netapp_volume.sql_server) == 0
    error_message = "The default NFS deployment must omit SQL storage."
  }
}

run "continuously_available_shares" {
  command = plan
  assert {
    condition = (
      toset(keys(azurerm_netapp_volume.sql_server)) == toset(["data", "log"]) &&
      azurerm_netapp_volume.sql_server["data"].storage_quota_in_gb == 512 &&
      azurerm_netapp_volume.sql_server["log"].storage_quota_in_gb == 128 &&
      alltrue([for k, v in azurerm_netapp_volume.sql_server :
        v.volume_path == "ledger-${k}" && v.resource_group_name == "rg-sql-storage" &&
        v.account_name == "anf-sql" && v.pool_name == "premium" && v.service_level == "Premium" &&
        v.zone == "1" && v.subnet_id == var.sql_server_layout.subnet_id &&
        v.smb_continuous_availability_enabled && v.security_style == "ntfs" && toset(v.protocols) == toset(["CIFS"])
      ])
    )
    error_message = "Keep distinct zonal continuously available SQL data and log shares on the AD-connected ANF pool."
  }
}
