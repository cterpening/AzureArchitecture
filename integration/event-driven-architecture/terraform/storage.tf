# Storage Account for Functions and Event Archive
resource "azurerm_storage_account" "main" {
  name                            = "st${var.project_name}${var.environment}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = var.storage_replication_type
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = true

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 7
    }
  }

  tags = local.common_tags
}

# Storage Container for Event Archive
resource "azurerm_storage_container" "event_archive" {
  count                 = var.enable_event_archive ? 1 : 0
  name                  = "event-archive"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Storage Container for Event Grid Dead-letter
resource "azurerm_storage_container" "deadletter" {
  name                  = "eventgrid-deadletter"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}
