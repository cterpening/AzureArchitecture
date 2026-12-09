mock_provider "azurerm" {}
mock_provider "azapi" {}

run "base_has_no_archive" {
  command = plan
  assert {
    condition     = length(azapi_resource.archive_table) == 0 && length(azurerm_linux_function_app.archive) == 0 && length(azurerm_cosmosdb_sql_container.archive) == 0
    error_message = "Archive tables, containers and functions must be opt-in."
  }
}
run "replicate_before_purging" {
  command = plan
  variables { archive = { producer_object_id = "00000000-0000-0000-0000-000000000001" } }
  assert {
    condition = (
      azurerm_storage_account.archive["primary"].location == "eastus2" && azurerm_storage_account.archive["secondary"].location == "westus2" &&
      alltrue([for s in azurerm_storage_account.archive : !s.shared_access_key_enabled && !s.allow_nested_items_to_be_public]) &&
      length(azapi_resource.archive_table) == 2 && alltrue([for t in azapi_resource.archive_table : t.name == "Archive"]) &&
      azurerm_cosmosdb_sql_container.archive["archive-hot"].partition_key_paths == tolist(["/tenantId"]) &&
      azurerm_cosmosdb_sql_container.archive["archive-hot"].default_ttl == null &&
      azurerm_cosmosdb_sql_container.archive["archive-leases"].partition_key_paths == tolist(["/id"]) &&
      azurerm_cosmosdb_sql_container.archive["archive-scan"].partition_key_paths == tolist(["/id"]) &&
      azurerm_service_plan.archive[0].sku_name == "S1" && length(azurerm_linux_function_app.archive) == 2 &&
      azurerm_linux_function_app.archive["replica"].app_settings["ARCHIVE_ROLE"] == "replica" &&
      azurerm_linux_function_app.archive["purger"].app_settings["AzureWebJobs.purger.Disabled"] == "true" &&
      alltrue([for f in azurerm_linux_function_app.archive : f.https_only && f.storage_uses_managed_identity]) &&
      length(azurerm_role_assignment.archive_writer) == 2 && length(azurerm_role_assignment.archive_reader) == 2 &&
      azurerm_role_assignment.archive_reader["primary"].role_definition_name == "Storage Table Data Reader" &&
      azurerm_role_assignment.archive_writer["secondary"].role_definition_name == "Storage Table Data Contributor" &&
      length(azurerm_role_assignment.archive_host) == 2 && length(azurerm_cosmosdb_sql_role_assignment.archive) == 5 &&
      azurerm_cosmosdb_sql_role_assignment.archive["write"].principal_id == var.archive.producer_object_id
    )
    error_message = "Expected two independent stores, separate identities, disabled native TTL and a staged purge timer."
  }
}
run "activate_verified_expiry" {
  command = plan
  variables { archive = { producer_object_id = "00000000-0000-0000-0000-000000000001", secondary_location = "centralus", start_purge = true } }
  assert {
    condition     = azurerm_storage_account.archive["secondary"].location == "centralus" && azurerm_linux_function_app.archive["purger"].app_settings["AzureWebJobs.purger.Disabled"] == "false"
    error_message = "Honor the selected secondary region and timer activation."
  }
}
run "reject_duplicate_region" {
  command = plan
  variables { archive = { producer_object_id = "00000000-0000-0000-0000-000000000001", secondary_location = "East US 2" } }
  expect_failures = [azurerm_storage_account.archive]
}
run "reject_invalid_producer" {
  command = plan
  variables { archive = { producer_object_id = "name" } }
  expect_failures = [var.archive]
}
