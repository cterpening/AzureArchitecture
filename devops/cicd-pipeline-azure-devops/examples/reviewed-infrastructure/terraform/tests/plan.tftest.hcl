mock_provider "azurerm" {}
override_resource {
  target          = azurerm_storage_account.records
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/recordsreview" }
  override_during = plan
}
variables {
  storage_name        = "recordsreview"
  resource_group_name = "rg-test"
  location            = "eastus"
  workspace_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/audit"
}
run "private_storage_and_telemetry" {
  command = plan
  assert {
    condition     = azurerm_storage_account.records.public_network_access == "Disabled" && !azurerm_storage_account.records.allow_nested_items_to_be_public && !azurerm_storage_account.records.shared_access_key_enabled && azurerm_storage_account.records.https_traffic_only_enabled && azurerm_storage_account.records.min_tls_version == "TLS1_2" && azurerm_monitor_diagnostic_setting.records.target_resource_id == azurerm_storage_account.records.id
    error_message = "The reviewed workload keeps public access, anonymous blobs and storage account keys disabled."
  }
}
