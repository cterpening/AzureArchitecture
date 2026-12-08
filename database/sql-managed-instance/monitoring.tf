# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.log_analytics_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_user_assigned_identity" "main" {
  name                = local.identity_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "sqlmi" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-sqlmi-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_mssql_managed_instance.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "SQLSecurityAuditEvents"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
# Keep the existing workload identity when upgrading a counted configuration.
moved {
  from = azurerm_user_assigned_identity.main[0]
  to   = azurerm_user_assigned_identity.main
}
