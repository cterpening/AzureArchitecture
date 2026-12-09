resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = local.log_analytics_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Diagnostic settings — Key Vault
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-kv-${var.environment}"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Diagnostic settings — ASCS Internal Load Balancer
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "ilb_ascs" {
  count = var.enable_monitoring && (var.enable_ha) ? 1 : 0

  name                       = "diag-ilb-ascs-${var.environment}"
  target_resource_id         = module.lb_ascs[0].resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Diagnostic settings — HANA Internal Load Balancer
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "ilb_hana" {
  count = var.enable_monitoring && (var.enable_ha) ? 1 : 0

  name                       = "diag-ilb-hana-${var.environment}"
  target_resource_id         = module.lb_hana[0].resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}
