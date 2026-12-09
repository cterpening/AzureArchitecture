mock_provider "azurerm" {}
mock_provider "azapi" {}

variables {
  producer_export = { client_cidr = "10.10.2.15/32" }
  object_bucket = {
    name                  = "published-files"
    path                  = "/published"
    fqdn                  = "objects.example.test"
    uid                   = 1500
    gid                   = 1501
    certificate_vault_uri = "https://cert-example.vault.azure.net"
    certificate_name      = "netapp-server"
    credentials_vault_uri = "https://s3-example.vault.azure.net"
    credentials_secret    = "published-bucket"
    fabric_workspace_id   = "00000000-0000-0000-0000-000000000003"
    fabric_gateway_id     = "00000000-0000-0000-0000-000000000004"
  }
}

override_resource {
  target          = azurerm_netapp_volume.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.NetApp/netAppAccounts/acct/capacityPools/pool/volumes/source"
    mount_target = [
      { ip_address = "10.10.1.4", smb_server_fqdn = "" },
      { ip_address = "10.10.1.5", smb_server_fqdn = "" }
    ]
  }
}

run "baseline_nfs_only" {
  command = plan
  variables {
    producer_export = null
    object_bucket   = null
  }
  assert {
    condition     = output.volume_mount_ip == tolist(["10.10.1.4", "10.10.1.5"])
    error_message = "NFS clients must receive the ordered list of IP addresses from every mount target."
  }
  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = length(azapi_resource.object_bucket) == 0 && length(azurerm_netapp_volume.main.export_policy_rule) == 0 && output.object_shortcut_contract == null && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "The existing NFS volume and monitoring deploy without object access."
  }
}

run "prepare_host_export" {
  command = plan
  variables {
    object_bucket   = null
    producer_export = { client_cidr = "10.10.2.15/32", bootstrap_root = true }
  }
  assert {
    condition = (
      length(azapi_resource.object_bucket) == 0 &&
      one(azurerm_netapp_volume.main.export_policy_rule).allowed_clients == toset(["10.10.2.15/32"]) &&
      one(azurerm_netapp_volume.main.export_policy_rule).root_access_enabled &&
      one(azurerm_netapp_volume.main.export_policy_rule).unix_read_write &&
      toset(one(azurerm_netapp_volume.main.export_policy_rule).protocol) == toset(["NFSv3"])
    )
    error_message = "Prepare the volume from only the approved bootstrap host."
  }
}

run "publish_read_only" {
  command = plan
  variables {
    enable_monitoring = false
    producer_export   = { client_cidr = "10.10.2.0/24" }
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      one(azurerm_netapp_volume.main.export_policy_rule).allowed_clients == toset([var.producer_export.client_cidr]) &&
      !one(azurerm_netapp_volume.main.export_policy_rule).root_access_enabled &&
      azapi_resource.object_bucket[0].parent_id == azurerm_netapp_volume.main.id &&
      jsondecode(azapi_resource.object_bucket[0].body).properties.permissions == "ReadOnly" &&
      jsondecode(azapi_resource.object_bucket[0].body).properties.path == "/published" &&
      jsondecode(azapi_resource.object_bucket[0].body).properties.fileSystemUser.nfsUser == { userId = 1500, groupId = 1501 } &&
      jsondecode(azapi_resource.object_bucket[0].body).properties.server == { fqdn = "objects.example.test", onCertificateConflictAction = "Fail" } &&
      jsondecode(azapi_resource.object_bucket[0].body).properties.akvDetails.credentialsAkvDetails.secretName == "published-bucket" &&
      output.object_shortcut_contract.bucket == "published-files"
    )
    error_message = "The bucket must be read-only and scoped to the source volume, directory, identity and named vault references."
  }
}

run "reject_volume_root" {
  command = plan
  variables {
    object_bucket = {
      name                  = "published-files"
      path                  = "/"
      fqdn                  = "objects.example.test"
      uid                   = 1500
      gid                   = 1501
      certificate_vault_uri = "https://cert-example.vault.azure.net"
      certificate_name      = "netapp-server"
      credentials_vault_uri = "https://s3-example.vault.azure.net"
      credentials_secret    = "published-bucket"
      fabric_workspace_id   = "00000000-0000-0000-0000-000000000003"
      fabric_gateway_id     = "00000000-0000-0000-0000-000000000004"
    }
  }
  expect_failures = [var.object_bucket]
}

run "reject_unscoped_publication" {
  command = plan
  variables {
    producer_export = null
  }
  expect_failures = [azurerm_netapp_volume.main]
}

run "reject_retained_bootstrap" {
  command = plan
  variables {
    producer_export = { client_cidr = "10.10.2.15/32", bootstrap_root = true }
  }
  expect_failures = [azurerm_netapp_volume.main]
}

run "reject_unrestricted_subnet" {
  command = plan
  variables {
    producer_export = { client_cidr = "0.0.0.0/0" }
  }
  expect_failures = [var.producer_export]
}

run "reject_bootstrap_subnet" {
  command = plan
  variables {
    object_bucket   = null
    producer_export = { client_cidr = "10.10.2.0/24", bootstrap_root = true }
  }
  expect_failures = [var.producer_export]
}
