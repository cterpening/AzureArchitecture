mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {}
override_resource {
  target          = azurerm_storage_account.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example/providers/Microsoft.Storage/storageAccounts/exampleforms"
  }
}

variables {
  project_name      = "forms"
  resource_suffix   = "sample"
  enable_monitoring = false
}
run "object_matcher" {
  command = plan
  variables {
    object_ocr = { document_reader_id = "00000000-0000-0000-0000-000000000014" }
  }
  assert {
    condition = (azurerm_linux_function_app.objects[0].https_only &&
      azurerm_linux_function_app.objects[0].site_config[0].application_stack[0].python_version == "3.12" &&
      azurerm_linux_function_app.objects[0].site_config[0].minimum_tls_version == "1.2" &&
      azurerm_role_assignment.object_document_reader[0].role_definition_name == "Cognitive Services User" &&
    azurerm_role_assignment.object_document_reader[0].principal_id == var.object_ocr.document_reader_id)
    error_message = "The Power Automate identity needs Read API access and a dedicated TLS matcher host."
  }
}

run "stage_training" {
  command = plan
  variables { custom_model = {} }
  assert {
    condition = (
      azurerm_key_vault.main.rbac_authorization_enabled &&
      azurerm_storage_account.main.allow_nested_items_to_be_public &&
      azurerm_storage_container.documents.container_access_type == "private" &&
      azurerm_storage_container.results.container_access_type == "private" &&
      alltrue([for container in azurerm_storage_container.models : container.container_access_type == "private"]) &&
      azurerm_storage_container.documents.storage_account_id == azurerm_storage_account.main.id &&
      azurerm_storage_container.results.storage_account_id == azurerm_storage_account.main.id &&
      alltrue([for container in azurerm_storage_container.models : container.storage_account_id == azurerm_storage_account.main.id])
    )
    error_message = "The vault must use RBAC and each container must stay private on the original storage account, which retains its existing public-container policy."
  }
  assert {
    condition     = azurerm_cognitive_account.docintel.identity[0].type == "SystemAssigned, UserAssigned" && length(azurerm_storage_container.models) == 2 && azurerm_role_assignment.training_reader[0].role_definition_name == "Storage Blob Data Reader" && length(azurerm_linux_function_app.forms) == 0
    error_message = "Stage private training access and defer the timer until a release is selected."
  }
}
run "deploy_version_consumer" {
  command = plan
  variables { custom_model = { model_id = "warehouse-v1" } }
  assert {
    condition     = azurerm_linux_function_app.forms[0].app_settings.MODEL_ID == "warehouse-v1" && azurerm_linux_function_app.forms[0].site_config[0].always_on && azurerm_linux_function_app.forms[0].site_config[0].application_stack[0].python_version == "3.12" && length(azurerm_role_assignment.form_blobs) == 3 && azurerm_role_assignment.form_blobs["release"].role_definition_name == "Storage Blob Data Reader"
    error_message = "Run only the named version with read-only release access and dedicated host storage."
  }
}
run "reject_unversioned_name" {
  command = plan
  variables { custom_model = { model_id = "latest" } }
  expect_failures = [var.custom_model]
}
