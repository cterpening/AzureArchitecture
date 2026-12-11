mock_provider "azurerm" {}

override_resource {
  target          = azurerm_storage_account.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg/providers/Microsoft.Storage/storageAccounts/stfilesyncdev" }
}

override_resource {
  target          = azurerm_storage_share.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg/providers/Microsoft.Storage/storageAccounts/stfilesyncdev/fileServices/default/shares/share-sync" }
}

variables {
  ad_ds = {
    domain_name         = "corp.example.org"
    forest_name         = "example.org"
    netbios_domain_name = "CORP"
    domain_guid         = "00000000-0000-0000-0000-000000000002"
    domain_sid          = "S-1-5-21-111-222-333"
    storage_sid         = "S-1-5-21-111-222-333-1001"
    groups = {
      readers      = "00000000-0000-0000-0000-000000000010"
      contributors = "00000000-0000-0000-0000-000000000011"
      acl_admins   = "00000000-0000-0000-0000-000000000012"
    }
  }
}

run "preserve_default" {
  command = plan
  variables { ad_ds = null }
  assert {
    condition = (
      length(azurerm_storage_account.main.azure_files_authentication) == 0 &&
      length(azurerm_role_assignment.smb_group) == 0
    )
    error_message = "Original deployments must omit AD DS settings and SMB role assignments."
  }
}

run "joined_share" {
  command = plan
  assert {
    condition = (
      one(azurerm_storage_account.main.azure_files_authentication).directory_type == "AD" &&
      one(azurerm_storage_account.main.azure_files_authentication).default_share_level_permission == "None" &&
      one(one(azurerm_storage_account.main.azure_files_authentication).active_directory).domain_name == var.ad_ds.domain_name &&
      one(one(azurerm_storage_account.main.azure_files_authentication).active_directory).forest_name == var.ad_ds.forest_name &&
      one(one(azurerm_storage_account.main.azure_files_authentication).active_directory).netbios_domain_name == var.ad_ds.netbios_domain_name &&
      one(one(azurerm_storage_account.main.azure_files_authentication).active_directory).domain_guid == var.ad_ds.domain_guid &&
      one(one(azurerm_storage_account.main.azure_files_authentication).active_directory).domain_sid == var.ad_ds.domain_sid &&
      one(one(azurerm_storage_account.main.azure_files_authentication).active_directory).storage_sid == var.ad_ds.storage_sid
    )
    error_message = "Use the joined domain and storage object's SIDs with explicit per-share grants."
  }
  assert {
    condition = (
      length(azurerm_role_assignment.smb_group) == 3 &&
      azurerm_role_assignment.smb_group["readers"].role_definition_name == "Storage File Data SMB Share Reader" &&
      azurerm_role_assignment.smb_group["contributors"].role_definition_name == "Storage File Data SMB Share Contributor" &&
      azurerm_role_assignment.smb_group["acl_admins"].role_definition_name == "Storage File Data SMB Admin" &&
      alltrue([for key, role in azurerm_role_assignment.smb_group :
        role.scope == azurerm_storage_share.main.id && role.principal_type == "Group" && role.principal_id == var.ad_ds.groups[key]
      ])
    )
    error_message = "Assign each synced group its role on share-sync."
  }
}

run "reject_overlapping_groups" {
  command = plan
  variables {
    ad_ds = merge(var.ad_ds, { groups = merge(var.ad_ds.groups, { readers = var.ad_ds.groups.acl_admins }) })
  }
  expect_failures = [var.ad_ds]
}
