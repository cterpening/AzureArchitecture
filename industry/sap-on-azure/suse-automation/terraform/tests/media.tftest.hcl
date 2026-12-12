mock_provider "azurerm" {}
variables {
  media_share_id  = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-sap-media/providers/Microsoft.Storage/storageAccounts/stsapmedia/fileServices/default/shares/install"
  reader_group_id = "22222222-2222-2222-2222-222222222222"
}
run "installation_media_readers" {
  command = plan
  assert {
    condition     = azurerm_role_assignment.media_reader.scope == var.media_share_id && azurerm_role_assignment.media_reader.role_definition_name == "Storage File Data SMB Share Reader" && azurerm_role_assignment.media_reader.principal_type == "Group"
    error_message = "Grant read access to the selected SMB share only."
  }
}
run "reject_storage_account_scope" {
  command = plan
  variables {
    media_share_id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-sap-media/providers/Microsoft.Storage/storageAccounts/stsapmedia"
  }
  expect_failures = [var.media_share_id]
}
