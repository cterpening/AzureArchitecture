# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "log-${local.name_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = merge(local.common_tags, var.tags)
}

resource "azurerm_monitor_diagnostic_setting" "hub" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-vhub"
  target_resource_id         = azurerm_vpn_gateway.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "GatewayDiagnosticLog"
  }

  enabled_log {
    category = "IKEDiagnosticLog"
  }

  enabled_log {
    category = "RouteDiagnosticLog"
  }

  enabled_log {
    category = "TunnelDiagnosticLog"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
