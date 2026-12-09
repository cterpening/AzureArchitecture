mock_provider "azurerm" {}
mock_provider "azapi" {}
run "base_only" {
  command = plan
  assert {
    condition     = length(azurerm_cosmosdb_sql_container.outbox) == 0 && length(azurerm_servicebus_namespace.outbox) == 0 && length(azurerm_linux_function_app.outbox) == 0 && azurerm_cosmosdb_sql_container.items.partition_key_paths == tolist(["/id"])
    error_message = "The sample items container must work without any outbox infrastructure."
  }
}
run "contact_workflow" {
  command = plan
  variables { outbox_producer_object_id = "00000000-0000-0000-0000-000000000001" }
  assert {
    condition = (
      azurerm_cosmosdb_sql_container.outbox["contact-events"].partition_key_paths == tolist(["/contactId"]) &&
      azurerm_cosmosdb_sql_container.outbox["contact-events"].default_ttl == -1 &&
      azurerm_cosmosdb_sql_container.outbox["outbox-leases"].partition_key_paths == tolist(["/id"]) &&
      azurerm_cosmosdb_sql_container.outbox["contact-views"].partition_key_paths == tolist(["/contactId"]) &&
      azurerm_servicebus_namespace.outbox[0].sku == "Standard" && !azurerm_servicebus_namespace.outbox[0].local_auth_enabled &&
      azurerm_servicebus_topic.events[0].requires_duplicate_detection && azurerm_servicebus_topic.events[0].duplicate_detection_history_time_window == "PT10M" &&
      azurerm_servicebus_subscription.view[0].requires_session && azurerm_servicebus_subscription.view[0].dead_lettering_on_message_expiration &&
      azurerm_servicebus_subscription.view[0].max_delivery_count == 10 && azurerm_servicebus_subscription.view[0].default_message_ttl == "P14D" &&
      azurerm_linux_function_app.outbox[0].storage_uses_managed_identity && azurerm_linux_function_app.outbox[0].app_settings["DATABASE"] == "db-cosmos" &&
      !azurerm_storage_account.outbox[0].shared_access_key_enabled && azurerm_service_plan.outbox[0].sku_name == "S1" &&
      length(azurerm_cosmosdb_sql_role_assignment.outbox) == 4 && azurerm_cosmosdb_sql_role_assignment.outbox["producer"].principal_id == var.outbox_producer_object_id &&
      azurerm_role_assignment.outbox_host[0].role_definition_name == "Storage Blob Data Owner" &&
      azurerm_role_assignment.outbox_send[0].role_definition_name == "Azure Service Bus Data Sender" &&
      azurerm_role_assignment.outbox_receive[0].role_definition_name == "Azure Service Bus Data Receiver"
    )
    error_message = "Expected an atomic per-contact source, separate leases and view, ordered duplicate detection, managed identity and scoped data access."
  }
}
run "invalid_principal" {
  command = plan
  variables { outbox_producer_object_id = "display-name" }
  expect_failures = [var.outbox_producer_object_id]
}
