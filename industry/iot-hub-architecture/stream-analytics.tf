# ---------------------------------------------------------------------------
# Stream Analytics — real-time telemetry processing
# ---------------------------------------------------------------------------

resource "azurerm_stream_analytics_job" "main" {
  name                                     = "asa-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location                                 = azurerm_resource_group.main.location
  resource_group_name                      = azurerm_resource_group.main.name
  compatibility_level                      = "1.2"
  data_locale                              = "en-US"
  events_late_arrival_max_delay_in_seconds = 60
  events_out_of_order_max_delay_in_seconds = 30
  events_out_of_order_policy               = "Adjust"
  output_error_policy                      = "Drop"
  streaming_units                          = var.stream_analytics_units

  # Query: route device telemetry to cold storage and forward alerts to Event Hubs
  # Replace with your actual telemetry schema and alert conditions
  transformation_query = <<-EOT
    -- Route all telemetry to cold storage (blob)
    SELECT
        IoTHub.ConnectionDeviceId AS deviceId,
        IoTHub.EnqueuedTime AS enqueuedTime,
        *
    INTO [output-blob-cold]
    FROM [input-iothub] TIMESTAMP BY IoTHub.EnqueuedTime;

    -- Forward high-temperature alerts to Event Hubs
    SELECT
        IoTHub.ConnectionDeviceId AS deviceId,
        IoTHub.EnqueuedTime AS eventTime,
        temperature,
        'HIGH_TEMPERATURE' AS alertType
    INTO [output-eventhub-alerts]
    FROM [input-iothub] TIMESTAMP BY IoTHub.EnqueuedTime
    WHERE temperature > 80;

    -- Write device state (latest reading) to Cosmos DB
    SELECT
        IoTHub.ConnectionDeviceId AS deviceId,
        IoTHub.EnqueuedTime AS lastSeen,
        temperature,
        humidity,
        pressure
    INTO [output-cosmos-state]
    FROM [input-iothub] TIMESTAMP BY IoTHub.EnqueuedTime;
  EOT

  tags = local.common_tags
}

# Input: IoT Hub built-in Event Hub-compatible endpoint
resource "azurerm_stream_analytics_stream_input_eventhub" "iothub" {
  name                         = "input-iothub"
  stream_analytics_job_name    = azurerm_stream_analytics_job.main.name
  resource_group_name          = azurerm_resource_group.main.name
  eventhub_consumer_group_name = azurerm_eventhub_consumer_group.stream_analytics.name
  eventhub_name                = azurerm_eventhub.telemetry.name
  servicebus_namespace         = azurerm_eventhub_namespace.main.name
  shared_access_policy_key     = azurerm_eventhub_authorization_rule.streamanalytics_listen.primary_key
  shared_access_policy_name    = azurerm_eventhub_authorization_rule.streamanalytics_listen.name

  serialization {
    type     = "Json"
    encoding = "UTF8"
  }
}

# Output: Blob Storage (cold path archive)
resource "azurerm_stream_analytics_output_blob" "cold_storage" {
  name                      = "output-blob-cold"
  stream_analytics_job_name = azurerm_stream_analytics_job.main.name
  resource_group_name       = azurerm_resource_group.main.name
  storage_account_name      = azurerm_storage_account.main.name
  storage_account_key       = azurerm_storage_account.main.primary_access_key
  storage_container_name    = azurerm_storage_container.telemetry.name
  path_pattern              = "{date}/{time}/{partition}"
  date_format               = "yyyy/MM/dd"
  time_format               = "HH"

  serialization {
    type            = "Json"
    encoding        = "UTF8"
    format          = "LineSeparated"
  }
}

# Output: Event Hubs alerts hub
resource "azurerm_stream_analytics_output_eventhub" "alerts" {
  name                      = "output-eventhub-alerts"
  stream_analytics_job_name = azurerm_stream_analytics_job.main.name
  resource_group_name       = azurerm_resource_group.main.name
  eventhub_name             = azurerm_eventhub.alerts.name
  servicebus_namespace      = azurerm_eventhub_namespace.main.name
  shared_access_policy_key  = azurerm_eventhub_namespace.main.default_primary_key
  shared_access_policy_name = "RootManageSharedAccessKey"

  serialization {
    type     = "Json"
    encoding = "UTF8"
    format   = "LineSeparated"
  }
}

# Output: Cosmos DB device state container
resource "azurerm_stream_analytics_output_cosmosdb" "device_state" {
  name                      = "output-cosmos-state"
  stream_analytics_job_name = azurerm_stream_analytics_job.main.name
  resource_group_name       = azurerm_resource_group.main.name
  cosmosdb_account_key      = azurerm_cosmosdb_account.main.primary_key
  cosmosdb_account_id       = azurerm_cosmosdb_account.main.id
  database                  = azurerm_cosmosdb_sql_database.iot.name
  container_name            = azurerm_cosmosdb_sql_container.device_state.name
  document_id               = "deviceId"
}

# Diagnostic settings — Stream Analytics
resource "azurerm_monitor_diagnostic_setting" "stream_analytics" {
  name                       = "diag-asa-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_stream_analytics_job.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "Execution" }
  enabled_log { category = "Authoring" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
