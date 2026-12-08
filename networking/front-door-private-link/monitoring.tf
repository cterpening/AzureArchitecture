# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${var.project_name}-${local.resource_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_monitor_diagnostic_setting" "frontdoor" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-afd-${local.resource_suffix}"
  target_resource_id         = azurerm_cdn_frontdoor_profile.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "FrontDoorAccessLog"
    retention_policy {
      enabled = true
      days    = local.log_retention_days
    }
  }

  enabled_log {
    category = "FrontDoorHealthProbeLog"
    retention_policy {
      enabled = true
      days    = local.log_retention_days
    }
  }

  enabled_log {
    category = "FrontDoorWebApplicationFirewallLog"
    retention_policy {
      enabled = true
      days    = local.log_retention_days
    }
  }

  metric {
    category = "AllMetrics"
    enabled  = true
    retention_policy {
      enabled = true
      days    = local.log_retention_days
    }
  }
}

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-front-door-pl"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}