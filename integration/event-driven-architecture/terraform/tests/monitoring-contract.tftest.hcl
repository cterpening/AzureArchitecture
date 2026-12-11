mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}

override_resource {
  target          = azurerm_eventgrid_event_subscription.servicebus
  override_during = plan
  # AzureRM computes this list when the configuration supplies no filter.
  values = { included_event_types = [] }
}

override_resource {
  target          = azurerm_servicebus_topic.events
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-test/providers/Microsoft.ServiceBus/namespaces/sb-test/topics/events" }
}

override_resource {
  target          = azurerm_eventgrid_topic.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-test/providers/Microsoft.EventGrid/topics/test" }
}

override_resource {
  target          = azurerm_storage_account.main
  override_during = plan
  values = {
    id                    = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/sttest"
    primary_blob_endpoint = "https://sttest.blob.core.windows.net/"
  }
}

override_resource {
  target          = azurerm_function_app_flex_consumption.eventgrid_processor
  override_during = plan
  values = {
    id       = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-test/providers/Microsoft.Web/sites/func-eg-test"
    identity = { principal_id = "00000000-0000-0000-0000-000000000005" }
  }
}

run "default_monitoring" {
  command = plan

  assert {
    condition = (
      azurerm_eventgrid_event_subscription.servicebus.scope == azurerm_eventgrid_topic.main.id &&
      azurerm_eventgrid_event_subscription.servicebus.service_bus_topic_id == azurerm_servicebus_topic.events.id &&
      length(azurerm_eventgrid_event_subscription.servicebus.included_event_types) == 0 &&
      azurerm_eventgrid_event_subscription.servicebus.retry_policy[0].max_delivery_attempts == 30 &&
      azurerm_eventgrid_event_subscription.servicebus.retry_policy[0].event_time_to_live == 1440 &&
      length(azurerm_eventgrid_event_subscription.servicebus.delivery_identity) == 0 &&
      length(azurerm_eventgrid_event_subscription.servicebus.dead_letter_identity) == 0 &&
      azurerm_eventgrid_event_subscription.servicebus.storage_blob_dead_letter_destination[0].storage_account_id == azurerm_storage_account.main.id &&
      azurerm_eventgrid_event_subscription.servicebus.storage_blob_dead_letter_destination[0].storage_blob_container_name == azurerm_storage_container.deadletter.name
    )
    error_message = "All topic events must route to the events Service Bus topic with the existing retry, TTL, delivery identity and dead-letter settings."
  }

  assert {
    condition = (
      azurerm_storage_account.main.allow_nested_items_to_be_public &&
      azurerm_storage_container.deadletter.container_access_type == "private" &&
      alltrue([for c in azurerm_storage_container.event_archive : c.container_access_type == "private"]) &&
      alltrue([for c in azurerm_storage_container.releases : c.container_access_type == "private"])
    )
    error_message = "Preserve the account setting and keep the archive, dead-letter and worker containers private."
  }

  assert {
    condition = (
      toset(keys(azurerm_service_plan.flex)) == toset(["eg", "sb"]) &&
      alltrue([for plan in azurerm_service_plan.flex : plan.sku_name == "FC1"]) &&
      toset([for container in azurerm_storage_container.releases : container.name]) == toset(["function-releases-eg", "function-releases-sb"]) &&
      alltrue([for app in [azurerm_function_app_flex_consumption.eventgrid_processor, azurerm_function_app_flex_consumption.servicebus_processor] :
      app.runtime_name == "dotnet-isolated" && app.runtime_version == "11.0" && app.storage_authentication_type == "SystemAssignedIdentity" && app.https_only]) &&
      azurerm_role_assignment.storage_contributor.role_definition_name == "Storage Blob Data Owner" &&
      azurerm_role_assignment.servicebus_host_storage.role_definition_name == "Storage Blob Data Owner"
    )
    error_message = "Both .NET 11 workers need their own FC1 plan and deployment container with identity-backed storage."
  }

  assert {
    condition = (
      length(azurerm_eventgrid_event_subscription.archive) == (var.configure_archive_subscription && var.enable_event_archive ? 1 : 0) &&
      alltrue([for subscription in azurerm_eventgrid_event_subscription.archive : subscription.event_delivery_schema == "CloudEventSchemaV1_0"]) &&
      length(azurerm_logic_app_workflow.main) == (var.enable_logic_apps ? 1 : 0) &&
      azurerm_function_app_flex_consumption.servicebus_processor.app_settings["EventSubscription"] == azurerm_servicebus_subscription.processor.name
    )
    error_message = "Archive subscriptions must wait for the published function and Service Bus settings must select the provisioned subscription."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables {
    enable_monitoring              = false
    enable_logic_apps              = false
    configure_archive_subscription = true
  }

  assert {
    condition = (
      azurerm_eventgrid_event_subscription.archive[0].azure_function_endpoint[0].function_id == "${azurerm_function_app_flex_consumption.eventgrid_processor.id}/functions/ArchiveEvent" &&
      azurerm_eventgrid_event_subscription.archive[0].storage_blob_dead_letter_destination[0].storage_account_id == azurerm_storage_account.main.id &&
      azurerm_eventgrid_event_subscription.archive[0].storage_blob_dead_letter_destination[0].storage_blob_container_name == azurerm_storage_container.deadletter.name
    )
    error_message = "The optional archive subscription must deliver to the published ArchiveEvent function and use the same dead-letter container."
  }

  assert {
    condition = (
      toset(keys(azurerm_service_plan.flex)) == toset(["eg", "sb"]) &&
      alltrue([for plan in azurerm_service_plan.flex : plan.sku_name == "FC1"]) &&
      toset([for container in azurerm_storage_container.releases : container.name]) == toset(["function-releases-eg", "function-releases-sb"]) &&
      alltrue([for app in [azurerm_function_app_flex_consumption.eventgrid_processor, azurerm_function_app_flex_consumption.servicebus_processor] :
      app.runtime_name == "dotnet-isolated" && app.runtime_version == "11.0" && app.storage_authentication_type == "SystemAssignedIdentity" && app.https_only]) &&
      azurerm_role_assignment.storage_contributor.role_definition_name == "Storage Blob Data Owner" &&
      azurerm_role_assignment.servicebus_host_storage.role_definition_name == "Storage Blob Data Owner"
    )
    error_message = "Both .NET 11 workers need their own FC1 plan and deployment container with identity-backed storage."
  }

  assert {
    condition = (
      length(azurerm_eventgrid_event_subscription.archive) == (var.configure_archive_subscription && var.enable_event_archive ? 1 : 0) &&
      alltrue([for subscription in azurerm_eventgrid_event_subscription.archive : subscription.event_delivery_schema == "CloudEventSchemaV1_0"]) &&
      length(azurerm_logic_app_workflow.main) == (var.enable_logic_apps ? 1 : 0) &&
      azurerm_function_app_flex_consumption.servicebus_processor.app_settings["EventSubscription"] == azurerm_servicebus_subscription.processor.name
    )
    error_message = "Archive subscriptions must wait for the published function and Service Bus settings must select the provisioned subscription."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}

run "archive_disabled" {
  command = plan

  variables {
    enable_event_archive           = false
    configure_archive_subscription = true
  }

  assert {
    condition = (
      length(azurerm_eventgrid_event_subscription.archive) == 0 &&
      length(azurerm_storage_container.event_archive) == 0 &&
      azurerm_eventgrid_event_subscription.servicebus.service_bus_topic_id == azurerm_servicebus_topic.events.id &&
      azurerm_eventgrid_event_subscription.servicebus.storage_blob_dead_letter_destination[0].storage_blob_container_name == azurerm_storage_container.deadletter.name
    )
    error_message = "Disabling archival must omit its container and Function subscription while preserving the Service Bus route and dead-letter destination."
  }
}
