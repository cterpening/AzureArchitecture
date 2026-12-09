mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      subscription_id = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
    }
  }
}
mock_provider "azapi" {}

override_resource {
  target          = azurerm_resource_group.main
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/rg-docs"
  }
}
override_resource {
  target          = azurerm_storage_account.forms
  override_during = plan
  values = {
    id                    = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/rg-docs/providers/Microsoft.Storage/storageAccounts/formslocal"
    primary_blob_endpoint = "https://formslocal.blob.core.windows.net/"
  }
}
mock_provider "random" {}

variables {
  resource_suffix = "local01"
}

run "base_pipeline" {
  command = plan
  assert {
    condition     = length(azapi_resource.mail_intake) == 0 && length(azurerm_linux_function_app.forms) == 0 && length(azurerm_cosmosdb_account.forms) == 0
    error_message = "Mail intake, worker and Cosmos must be opt-in."
  }
}

run "staged_mail_processing" {
  command = plan
  variables {
    pdf_mail = { connection_name = "mail-test", trusted_sender = "forms@example.org" }
  }
  assert {
    condition = (
      jsondecode(azapi_resource.mail_intake[0].body).properties.state == "Disabled" && var.pdf_mail.model_id == "prebuilt-invoice" &&
      azurerm_storage_account.forms[0].is_hns_enabled && !azurerm_storage_account.forms[0].shared_access_key_enabled &&
      !azurerm_storage_account.forms[0].allow_nested_items_to_be_public &&
      toset(keys(azapi_resource.forms_container)) == toset(["pdf-pages", "pdf-inbox", "pdf-results"]) &&
      azurerm_linux_function_app.forms[0].app_settings["DI_MODEL"] == "prebuilt-invoice" &&
      azurerm_linux_function_app.forms[0].storage_uses_managed_identity && azurerm_linux_function_app.forms[0].https_only &&
      !azurerm_cosmosdb_account.forms[0].local_authentication_enabled && azurerm_cosmosdb_sql_container.pages[0].partition_key_paths == tolist(["/documentId"]) &&
      length(azurerm_cosmosdb_sql_role_assignment.forms_writer) == 1 && length(azurerm_role_assignment.forms_host) == 3 &&
      azurerm_role_assignment.forms_analyze[0].role_definition_name == "Cognitive Services User" &&
      azurerm_role_assignment.mail_inbox[0].role_definition_name == "Storage Blob Data Contributor"
    )
    error_message = "Expected the managed-identity worker, private HNS containers, DI, and a page index."
  }
}

run "invalid_sender" {
  command = plan
  variables {
    pdf_mail = { connection_name = "mail-test", trusted_sender = "one@example.org,two@example.org" }
  }
  expect_failures = [var.pdf_mail]
}

run "active_mail_intake" {
  command = plan
  variables {
    pdf_mail = { connection_name = "mail-test", trusted_sender = "forms@example.org", model_id = "approved-model", start_intake = true }
  }
  assert {
    condition = (
      jsondecode(azapi_resource.mail_intake[0].body).properties.state == "Enabled" &&
      jsondecode(azapi_resource.mail_intake[0].body).properties.definition.actions.Attachments.actions.Pdf.actions.Store.inputs.headers["x-ms-date"] == "@utcNow('r')" &&
      jsondecode(azapi_resource.mail_intake[0].body).properties.parameters.trustedSender.value == "forms@example.org" &&
      endswith(jsondecode(azapi_resource.mail_intake[0].body).properties.parameters["$connections"].value.office365.connectionId, "/Microsoft.Web/connections/mail-test") &&
      azurerm_linux_function_app.forms[0].app_settings["DI_MODEL"] == "approved-model"
    )
    error_message = "Activate only the chosen mailbox, trusted sender and recognition model."
  }
}
