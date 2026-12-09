# ---------------------------------------------------------------------------
# Optional CAF monitoring — controlled by var.enable_monitoring (default: true)
# Set enable_monitoring = false to deploy without Log Analytics / diagnostics.
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "log-azure-migrate-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.tags
}

# Project diagnostics require a supported Azure Migrate resource and category in the target subscription.

resource "azurerm_monitor_diagnostic_setting" "utility_blob" {
  count                      = var.enable_monitoring && var.enable_utility_blob_logs ? 1 : 0
  name                       = "diag-migrate-utility-blob"
  target_resource_id         = "${azurerm_storage_account.this.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  dynamic "enabled_log" {
    for_each = toset(["StorageRead", "StorageWrite", "StorageDelete"])
    content {
      category = enabled_log.value
    }
  }
}
