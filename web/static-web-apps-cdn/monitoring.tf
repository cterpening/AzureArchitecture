# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "cdn_diag" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-cdn-${local.resource_suffix}"
  target_resource_id         = azurerm_cdn_endpoint.assets.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "AzureCdnAccessLog"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "storage_diag" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-st-${local.resource_suffix}"
  target_resource_id         = "${azurerm_storage_account.assets.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-static-cdn"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}