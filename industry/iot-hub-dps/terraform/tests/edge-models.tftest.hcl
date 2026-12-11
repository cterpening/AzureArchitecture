mock_provider "azurerm" {}

run "baseline" {
  command = plan
  assert {
    condition     = length(azurerm_storage_account.models) == 0
    error_message = "Provision model storage only for an edge inference deployment."
  }
}

run "confined_model_access" {
  command = plan
  variables {
    edge_models = {
      account_name = "stedgemodeldemo"
      reader_id    = "00000000-0000-0000-0000-000000000011"
      publisher_id = "00000000-0000-0000-0000-000000000012"
    }
  }
  override_resource {
    target          = azurerm_storage_container.models[0]
    override_during = plan
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/demo/providers/Microsoft.Storage/storageAccounts/stedgemodeldemo/blobServices/default/containers/edge-models"
    }
  }
  assert {
    condition = (!azurerm_storage_account.models[0].shared_access_key_enabled &&
      !azurerm_storage_account.models[0].allow_nested_items_to_be_public &&
      azurerm_storage_container.models[0].container_access_type == "private" &&
      azurerm_role_assignment.model_reader[0].scope == azurerm_storage_container.models[0].id &&
      azurerm_role_assignment.model_reader[0].principal_id == var.edge_models.reader_id &&
      azurerm_role_assignment.model_reader[0].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.model_publisher[0].scope == azurerm_storage_container.models[0].id &&
      azurerm_role_assignment.model_publisher[0].role_definition_name == "Storage Blob Data Contributor" &&
    azurerm_role_assignment.model_publisher[0].principal_id == var.edge_models.publisher_id)
    error_message = "Private artifacts require two distinct, container-scoped data roles."
  }
}
