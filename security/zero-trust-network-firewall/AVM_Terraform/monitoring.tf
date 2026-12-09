# ---------------------------------------------------------------------------
# Log Analytics Workspace
# ---------------------------------------------------------------------------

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
# Diagnostic Settings — Azure Firewall
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "firewall" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-afw-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_firewall.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "AzureFirewallApplicationRule"
  }

  enabled_log {
    category = "AzureFirewallNetworkRule"
  }

  enabled_log {
    category = "AzureFirewallDnsProxy"
  }

  enabled_log {
    category = "AZFWApplicationRule"
  }

  enabled_log {
    category = "AZFWNetworkRule"
  }

  enabled_log {
    category = "AZFWNatRule"
  }

  enabled_log {
    category = "AZFWIdpsSignature"
  }

  enabled_log {
    category = "AZFWThreatIntel"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Diagnostic Settings — Virtual Network
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "vnet" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-vnet-${var.project_name}-${var.environment}"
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

# ---------------------------------------------------------------------------
# Diagnostic Settings — Bastion (conditional)
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "bastion" {
  count                      = var.enable_monitoring && (var.enable_bastion) ? 1 : 0
  name                       = "diag-bas-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_bastion_host.main[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "BastionAuditLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Diagnostic Settings — Firewall Public IP
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "firewall_pip" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-pip-afw-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_public_ip.firewall.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "DDoSProtectionNotifications"
  }

  enabled_log {
    category = "DDoSMitigationFlowLogs"
  }

  enabled_log {
    category = "DDoSMitigationReports"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# Alert Rule — High Firewall threat intel hits
# ---------------------------------------------------------------------------

resource "azurerm_monitor_action_group" "security" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "ag-security-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "security"
  tags                = local.common_tags
}

resource "azurerm_monitor_metric_alert" "firewall_health" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "alert-afw-health-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_firewall.main.id]
  description         = "Alert when Azure Firewall health drops below 100%"
  severity            = 2
  tags                = local.common_tags

  criteria {
    metric_namespace = "Microsoft.Network/azureFirewalls"
    metric_name      = "FirewallHealth"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 90
  }

  action {
    action_group_id = azurerm_monitor_action_group.security[0].id
  }
}
