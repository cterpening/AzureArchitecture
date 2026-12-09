mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {}
variables {
  project_name      = "forms"
  resource_suffix   = "sample"
  enable_monitoring = false
}
run "stage_training" {
  command = plan
  variables { custom_model = {} }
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
