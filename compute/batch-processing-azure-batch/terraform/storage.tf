# Storage Account for Batch data
resource "azurerm_storage_account" "main" {
  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = local.location
  account_tier             = var.storage_account_tier
  account_replication_type = var.storage_account_replication_type
  account_kind             = "StorageV2"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false

  blob_properties {
    versioning_enabled = var.enable_storage_versioning

    delete_retention_policy {
      days = var.storage_delete_retention_days
    }

    container_delete_retention_policy {
      days = var.storage_delete_retention_days
    }
  }

  network_rules {
    default_action             = var.enable_vnet_integration ? "Deny" : "Allow"
    bypass                     = ["AzureServices"]
    ip_rules                   = var.allowed_ip_ranges
    virtual_network_subnet_ids = var.enable_vnet_integration ? [azurerm_subnet.batch[0].id] : []
  }

  tags = local.common_tags
}

# Storage Containers
resource "azurerm_storage_container" "containers" {
  for_each = toset(local.storage_containers)

  name                  = each.value
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Storage Account Diagnostic Settings
resource "azurerm_monitor_diagnostic_setting" "storage" {
  count = var.enable_monitoring && (var.enable_diagnostic_settings) ? 1 : 0

  name                       = "diag-storage"
  target_resource_id         = "${azurerm_storage_account.main.id}/blobServices/default"
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  enabled_log {
    category = "StorageDelete"
  }

  enabled_metric {
    category = "Transaction"
  }

  enabled_metric {
    category = "Capacity"
  }
}