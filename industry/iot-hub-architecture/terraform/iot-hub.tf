# ---------------------------------------------------------------------------
# IoT Hub
# ---------------------------------------------------------------------------

resource "azurerm_iothub" "main" {
  name                = "iot-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  sku {
    name     = var.iothub_sku
    capacity = var.iothub_capacity
  }

  cloud_to_device {
    max_delivery_count = 10
    default_ttl        = "PT1H"
    feedback {
      time_to_live       = "PT1H"
      max_delivery_count = 10
      lock_duration      = "PT60S"
    }
  }

  # Route device telemetry to Event Hubs for downstream processing
  route {
    name           = "telemetry-to-eventhub"
    source         = "DeviceMessages"
    condition      = "true"
    endpoint_names = ["events-telemetry"]
    enabled        = true
  }

  # Route twin change events for device state tracking
  route {
    name           = "twin-changes"
    source         = "TwinChangeEvents"
    condition      = "true"
    endpoint_names = ["events-telemetry"]
    enabled        = true
  }

  endpoint {
    type                       = "AzureIotHub.EventHub"
    connection_string          = azurerm_eventhub_authorization_rule.iothub_send.primary_connection_string
    name                       = "events-telemetry"
    batch_frequency_in_seconds = 60
    max_chunk_size_in_bytes    = 10485760
    encoding                   = "JSON"
  }

  # Fallback route: unmatched messages go to built-in endpoint
  fallback_route {
    source         = "DeviceMessages"
    condition      = "true"
    endpoint_names = ["events"]
    enabled        = true
  }

  dynamic "identity" {
    for_each = var.private_upload == null ? [] : [1]
    content { type = "SystemAssigned" }
  }

  file_upload {
    authentication_type = local.activate_private_upload ? "identityBased" : "keyBased"
    connection_string   = local.activate_private_upload ? data.azurerm_storage_account.private_upload[0].primary_blob_connection_string : azurerm_storage_account.main.primary_blob_connection_string
    container_name      = local.activate_private_upload ? "uploads" : azurerm_storage_container.iothub_uploads.name
    sas_ttl             = local.activate_private_upload ? "PT15M" : "PT1H"
    notifications       = true
    lock_duration       = "PT1M"
    default_ttl         = "PT1H"
    max_delivery_count  = 10
  }

  tags = local.common_tags
}

# Diagnostic settings — IoT Hub
resource "azurerm_monitor_diagnostic_setting" "iothub" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-iothub-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_iothub.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log { category = "Connections" }
  enabled_log { category = "DeviceTelemetry" }
  enabled_log { category = "C2DCommands" }
  enabled_log { category = "DeviceIdentityOperations" }
  enabled_log { category = "FileUploadOperations" }
  enabled_log { category = "Routes" }
  enabled_log { category = "D2CTwinOperations" }
  enabled_log { category = "C2DTwinOperations" }
  enabled_log { category = "TwinQueries" }
  enabled_log { category = "JobsOperations" }
  enabled_log { category = "DirectMethods" }

  enabled_metric {
    category = "AllMetrics"
  }
}

# ---------------------------------------------------------------------------
# IoT Hub Device Provisioning Service (DPS)
# ---------------------------------------------------------------------------

resource "azurerm_iothub_dps" "main" {
  name                = "provs-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_policy   = "Hashed"

  sku {
    name     = "S1"
    capacity = 1
  }

  # Link DPS to the IoT Hub for automatic device assignment
  linked_hub {
    connection_string       = "HostName=${azurerm_iothub.main.hostname};SharedAccessKeyName=iothubowner;SharedAccessKey=${azurerm_iothub.main.shared_access_policy[0].primary_key}"
    location                = azurerm_resource_group.main.location
    allocation_weight       = 100
    apply_allocation_policy = true
  }

  tags = local.common_tags
}
