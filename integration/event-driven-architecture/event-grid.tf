# ============================================================================
# Event Grid Resources
# ============================================================================

# Event Grid Topic
resource "azurerm_eventgrid_topic" "main" {
  name                = "evgt-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

# Event Grid Subscription - Archive to Storage
resource "azurerm_eventgrid_event_subscription" "archive" {
  count                 = var.enable_event_archive && var.configure_archive_subscription ? 1 : 0
  event_delivery_schema = "CloudEventSchemaV1_0"
  name                  = "archive-subscription"
  scope                 = azurerm_eventgrid_topic.main.id

  storage_blob_dead_letter_destination {
    storage_account_id          = azurerm_storage_account.main.id
    storage_blob_container_name = azurerm_storage_container.deadletter.name
  }

  azure_function_endpoint {
    function_id                       = "${azurerm_function_app_flex_consumption.eventgrid_processor.id}/functions/ArchiveEvent"
    max_events_per_batch              = 1
    preferred_batch_size_in_kilobytes = 64
  }

  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440 # 24 hours
  }
}

# Event Grid Subscription - Route to Service Bus
resource "azurerm_eventgrid_event_subscription" "servicebus" {
  name  = "servicebus-subscription"
  scope = azurerm_eventgrid_topic.main.id

  service_bus_topic_endpoint_id = azurerm_servicebus_topic.events.id

  storage_blob_dead_letter_destination {
    storage_account_id          = azurerm_storage_account.main.id
    storage_blob_container_name = azurerm_storage_container.deadletter.name
  }

  retry_policy {
    max_delivery_attempts = 30
    event_time_to_live    = 1440
  }
}