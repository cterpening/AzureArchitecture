mock_provider "azurerm" {}

variables {
  workload = "docdemo123"
}

run "default_host" {
  command = plan
  assert {
    condition = (
      !contains(keys(azurerm_linux_function_app.main.app_settings), "CLASSIFIER_ID") &&
      length(azurerm_cosmosdb_account.metadata) == 0 && length(azurerm_servicebus_queue.classify) == 0 &&
      length(azurerm_storage_container.documents) == 0 && length(azurerm_cognitive_account.classifier) == 0
    )
    error_message = "Keep optional processing services and their settings off for the original host."
  }
}

run "classification_enabled" {
  command = plan
  variables {
    document_classifier_id = "intake-v1"
    enable_monitoring      = false
  }
  assert {
    condition = (
      azurerm_linux_function_app.main.app_settings["CLASSIFIER_ID"] == "intake-v1" &&
      azurerm_linux_function_app.main.app_settings["ClassifyBus__fullyQualifiedNamespace"] == "docs-docdemo123-dev.servicebus.windows.net" &&
      azurerm_cognitive_account.classifier[0].kind == "FormRecognizer" && !azurerm_cognitive_account.classifier[0].local_auth_enabled &&
      !azurerm_servicebus_namespace.documents[0].local_auth_enabled && azurerm_servicebus_queue.classify[0].name == "classify" &&
      azurerm_storage_container.documents[0].container_access_type == "private" &&
      !azurerm_cosmosdb_account.metadata[0].local_authentication_enabled &&
      azurerm_cosmosdb_sql_container.manifests[0].partition_key_paths == tolist(["/id"]) &&
      azurerm_role_assignment.read_documents[0].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.receive_commands[0].role_definition_name == "Azure Service Bus Data Receiver" &&
      azurerm_role_assignment.classify_documents[0].role_definition_name == "Cognitive Services User" &&
      length(azurerm_cosmosdb_sql_role_assignment.write_manifest) == 1
    )
    error_message = "The optional worker needs the trained ID, scoped data-plane grants and protected input and outputs."
  }
}

run "invalid_classifier" {
  command = plan
  variables { document_classifier_id = "outer/name" }
  expect_failures = [var.document_classifier_id]
}
