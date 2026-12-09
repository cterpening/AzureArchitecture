mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      subscription_id = "00000000-0000-0000-0000-000000000001"
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
    }
  }
}
mock_provider "random" {}
variables {
  project_name      = "imagegallery"
  resource_suffix   = "longtestsuffix"
  enable_monitoring = false
}
run "ordinary_search" {
  command = plan
  assert {
    condition     = length(azurerm_storage_account.image_assets) == 0 && length(azurerm_role_assignment.image) == 0 && length(azurerm_storage_account.corpus.name) <= 24 && length(azurerm_key_vault.main.name) <= 24
    error_message = "Keep the ordinary starter independent and its account names deployable."
  }
}
run "managed_image_search" {
  command = plan
  variables {
    image_serving = {
      foundry_name           = "examplefoundry"
      foundry_resource_group = "rg-foundry"
      reader_principal_id    = "00000000-0000-0000-0000-000000000004"
    }
  }
  assert {
    condition = (
      azurerm_search_service.main.authentication_failure_mode == "http403" &&
      azurerm_storage_container.image_assets[0].container_access_type == "private" &&
      !azurerm_storage_account.image_assets[0].allow_nested_items_to_be_public &&
      azurerm_role_assignment.image["write"].role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.image["read"].principal_id == var.image_serving.reader_principal_id &&
      azurerm_role_assignment.image["query"].role_definition_name == "Search Index Data Reader" &&
      endswith(azurerm_role_assignment.image["inference"].scope, "/rg-foundry/providers/Microsoft.CognitiveServices/accounts/examplefoundry") &&
      azurerm_role_assignment.image["extract"].role_definition_name == "Cognitive Services User" &&
      azurerm_role_assignment.search_storage.role_definition_name == "Storage Blob Data Reader"
    )
    error_message = "Ingestion must use private assets, read-only originals and Foundry inference; the reader has separate access."
  }
}
