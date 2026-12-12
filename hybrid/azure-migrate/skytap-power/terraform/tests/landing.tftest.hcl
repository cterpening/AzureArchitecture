mock_provider "azurerm" {}
variables {
  storage_account_id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/pilot/providers/Microsoft.Storage/storageAccounts/powerpilot"
  backup_writer_object_id  = "22222222-2222-2222-2222-222222222222"
  restore_reader_object_id = "33333333-3333-3333-3333-333333333333"
}
run "container_boundary" {
  command = plan
  assert {
    condition = (
      azurerm_storage_container.pilot.container_access_type == "private" &&
      azurerm_role_assignment.reader.role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.writer.role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.reader.scope == azurerm_role_assignment.writer.scope &&
      endswith(azurerm_role_assignment.reader.scope, "/blobServices/default/containers/skytap-power-pilot")
    )
    error_message = "The restored guest must only read the private pilot container."
  }
}
run "reject_shared_identity" {
  command = plan
  variables { restore_reader_object_id = "22222222-2222-2222-2222-222222222222" }
  expect_failures = [azurerm_role_assignment.reader]
}
