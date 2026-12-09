mock_provider "azapi" {}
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

run "default_monitoring" {
  command = plan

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
