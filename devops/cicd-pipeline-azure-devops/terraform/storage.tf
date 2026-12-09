# Storage Account for pipeline artifacts and logs
resource "azurerm_storage_account" "main" {
  name                            = local.storage_account_name
  location                        = azurerm_resource_group.main.location
  resource_group_name             = azurerm_resource_group.main.name
  account_tier                    = "Standard"
  account_replication_type        = var.environment == "prod" ? "GRS" : "LRS"
  allow_nested_items_to_be_public = true
  account_kind                    = "StorageV2"
  min_tls_version                 = "TLS1_2"

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 7
    }

    container_delete_retention_policy {
      days = 7
    }
  }

  tags = local.common_tags
}

# Container for build artifacts
resource "azurerm_storage_container" "artifacts" {
  name                  = "artifacts"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Container for logs
resource "azurerm_storage_container" "logs" {
  name                  = "logs"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Container for backups
resource "azurerm_storage_container" "backups" {
  name                  = "backups"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Container for vulnerability assessment (if enabled)
resource "azurerm_storage_container" "vulnerability_assessment" {
  count = var.enable_sql_threat_detection ? 1 : 0

  name                  = "vulnerability-assessment"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

# Diagnostic settings for Storage Account
resource "azurerm_monitor_diagnostic_setting" "storage" {
  count = var.enable_monitoring ? 1 : 0

  name                       = "${local.storage_account_name}-diagnostics"
  target_resource_id         = azurerm_storage_account.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_metric {
    category = "Transaction"
  }
}