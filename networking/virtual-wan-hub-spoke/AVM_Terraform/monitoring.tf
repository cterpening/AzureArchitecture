# ---------------------------------------------------------------------------
# Optional CAF monitoring â€” set enable_monitoring = false to skip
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

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-virtual-wan-hub-spoke"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

# This topology provisions the WAN, hub and spoke connections. Virtual WAN diagnostic logging applies to gateway or firewall resources outside this starter.

resource "azurerm_monitor_diagnostic_setting" "firewall" {
  count                      = var.enable_monitoring && var.deploy_firewall ? 1 : 0
  name                       = "diag-hub-firewall"
  target_resource_id         = azurerm_firewall.hub[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log { category_group = "allLogs" }
  enabled_metric { category = "AllMetrics" }
}
