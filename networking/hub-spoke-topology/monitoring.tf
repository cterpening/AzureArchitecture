# ---------------------------------------------------------------------------
# Optional CAF monitoring — controlled by var.enable_monitoring (default: true)
# Set enable_monitoring = false to deploy without Log Analytics / diagnostics.
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0

  name                = "log-hub-spoke-topology-prod"
  resource_group_name = azurerm_resource_group.network.name
  location            = azurerm_resource_group.network.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  count = var.enable_monitoring && var.enable_firewall ? 1 : 0

  name                       = "diag-hub-spoke-topology-prod"
  target_resource_id         = azurerm_firewall.hub[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Hub diagnostics do not require a firewall.
resource "azurerm_monitor_diagnostic_setting" "hub" {
  count = var.enable_monitoring ? 1 : 0

  name                       = "diag-hub-spoke-topology"
  target_resource_id         = azurerm_virtual_network.hub.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "VMProtectionAlerts"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
