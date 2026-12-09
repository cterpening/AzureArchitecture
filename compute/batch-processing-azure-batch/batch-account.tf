# Azure Batch Account
resource "azurerm_batch_account" "main" {
  name                                = local.batch_account_name
  resource_group_name                 = azurerm_resource_group.main.name
  location                            = local.location
  pool_allocation_mode                = var.batch_pool_allocation_mode
  storage_account_id                  = azurerm_storage_account.main.id
  storage_account_authentication_mode = "StorageKeys"

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

# Batch Account Diagnostic Settings
resource "azurerm_monitor_diagnostic_setting" "batch" {
  count = var.enable_monitoring && (var.enable_diagnostic_settings) ? 1 : 0

  name                       = "diag-batch"
  target_resource_id         = azurerm_batch_account.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  dynamic "enabled_log" {
    for_each = local.batch_log_categories
    content {
      category = enabled_log.value
    }
  }

  enabled_metric {
    category = "AllMetrics"
  }
}