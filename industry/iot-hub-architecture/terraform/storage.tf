# ---------------------------------------------------------------------------
# Storage Account — cold path telemetry archive + IoT Hub file uploads
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "main" {
  name                            = "st${var.project_name}${var.environment}${local.resource_suffix}"
  location                        = azurerm_resource_group.main.location
  resource_group_name             = azurerm_resource_group.main.name
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"

  blob_properties {
    # Soft delete for blob recovery
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  tags = local.common_tags
}

# Container for raw telemetry archive (Stream Analytics output)
resource "azurerm_storage_container" "telemetry" {
  name                  = "telemetry"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Container for IoT Hub device file uploads
resource "azurerm_storage_container" "iothub_uploads" {
  name                  = "device-uploads"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Lifecycle policy — tier telemetry blobs to cool then archive
resource "azurerm_storage_management_policy" "telemetry" {
  storage_account_id = azurerm_storage_account.main.id

  rule {
    name    = "telemetry-tiering"
    enabled = true

    filters {
      blob_types   = ["blockBlob"]
      prefix_match = ["telemetry/"]
    }

    actions {
      base_blob {
        tier_to_cool_after_days_since_modification_greater_than    = 30
        tier_to_archive_after_days_since_modification_greater_than = 90
        delete_after_days_since_modification_greater_than          = 365
      }
    }
  }
}

# Diagnostic settings — Storage Account blob service
resource "azurerm_monitor_diagnostic_setting" "storage_blob" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-st-${var.project_name}-${var.environment}"
  target_resource_id         = "${azurerm_storage_account.main.id}/blobServices/default"
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log { category = "StorageRead" }
  enabled_log { category = "StorageWrite" }
  enabled_log { category = "StorageDelete" }

  enabled_metric {
    category = "AllMetrics"
  }
}
