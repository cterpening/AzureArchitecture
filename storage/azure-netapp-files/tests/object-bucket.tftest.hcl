mock_provider "azurerm" {}
mock_provider "azapi" {}

override_resource {
  target          = azurerm_netapp_volume.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.NetApp/netAppAccounts/acct/capacityPools/pool/volumes/source"
  }
}

run "baseline_nfs_only" {
  command = plan
  assert {
    condition     = length(azapi_resource.object_bucket) == 0 && output.object_shortcut_contract == null && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "The existing NFS volume and monitoring deploy without object access."
  }
}

run "publish_read_only" {
  command = plan
  variables {
    enable_monitoring = false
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
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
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
