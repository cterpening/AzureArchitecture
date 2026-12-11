mock_provider "azurerm" {}
mock_provider "azapi" {}
variables {
  oracle_layout = {
    sid           = "OR1"
    zone          = "1"
    db_host_ipv4  = "10.10.2.10"
    pool_size_tib = 4
    volumes = {
      ora-data1      = { gib = 1024, mibps = 128 }
      ora-log        = { gib = 256, mibps = 32 }
      ora-log-mirror = { gib = 256, mibps = 32 }
      ora-backup     = { gib = 1024, mibps = 64 }
    }
  }
}

run "oracle_excluded_by_default" {
  command = plan
  variables { oracle_layout = null }
  assert {
    condition     = length(azurerm_netapp_volume_group_oracle.database) == 0 && length(azurerm_netapp_pool.oracle) == 0
    error_message = "Keep the original general-purpose volume and pool unless Oracle placement is requested."
  }
}

run "database_layout" {
  command = plan
  assert {
    condition = (
      azurerm_netapp_pool.oracle[0].qos_type == "Manual" && azurerm_netapp_pool.oracle[0].service_level == "Premium" &&
      azurerm_netapp_volume_group_oracle.database[0].application_identifier == "OR1" &&
      toset([for v in azurerm_netapp_volume_group_oracle.database[0].volume : v.volume_spec_name]) == toset(keys(var.oracle_layout.volumes)) &&
      alltrue([for v in azurerm_netapp_volume_group_oracle.database[0].volume :
        v.zone == "1" && v.volume_path == "or1-${v.volume_spec_name}" && toset(v.protocols) == toset(["NFSv3"]) &&
        v.tags == tomap(local.tags) && v.storage_quota_in_gb == var.oracle_layout.volumes[v.volume_spec_name].gib &&
        v.throughput_in_mibps == var.oracle_layout.volumes[v.volume_spec_name].mibps &&
        one(v.export_policy_rule).allowed_clients == "10.10.2.10/32" && one(v.export_policy_rule).unix_read_write &&
        !one(v.export_policy_rule).root_access_enabled
      ])
    )
    error_message = "Place the data, redo, mirror and recovery volumes next to the DB with individual quotas and root-squashed NFSv3 host exports."
  }
}

run "single_host_bootstrap" {
  command = plan
  variables { oracle_layout = merge(var.oracle_layout, { bootstrap_root = true }) }
  assert {
    condition     = alltrue([for v in azurerm_netapp_volume_group_oracle.database[0].volume : one(v.export_policy_rule).allowed_clients == "10.10.2.10/32" && one(v.export_policy_rule).root_access_enabled])
    error_message = "Initialization must retain the single authorized host."
  }
}

run "reject_oversubscribed_pool" {
  command = plan
  variables { oracle_layout = merge(var.oracle_layout, { volumes = merge(var.oracle_layout.volumes, { ora-data1 = { gib = 1024, mibps = 200 } }) }) }
  expect_failures = [var.oracle_layout]
}
