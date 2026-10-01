# Log Analytics Workspace
resource "azurerm_log_analytics_workspace" "main" {
  count = var.enable_monitoring ? 1 : 0
  name                = local.log_analytics_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days
  tags                = local.common_tags
}

# Network Watcher
resource "azurerm_network_watcher" "main" {
  count = var.enable_monitoring ? 1 : 0
  count               = var.enable_network_watcher ? 1 : 0
  name                = local.network_watcher_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Storage Account for NSG Flow Logs
resource "azurerm_storage_account" "flow_logs" {
  count = var.enable_monitoring ? 1 : 0
  count                    = var.enable_nsg_flow_logs ? 1 : 0
  name                     = "stflowlogs${replace(local.resource_suffix, "-", "")}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.common_tags
}

# NSG Flow Logs for DMZ Subnet
resource "azurerm_network_watcher_flow_log" "dmz" {
  count = var.enable_monitoring ? 1 : 0
  count                     = var.enable_nsg_flow_logs ? 1 : 0
  name                      = "nwfl-dmz-${local.resource_suffix}"
  network_watcher_name      = azurerm_network_watcher.main[0].name
  resource_group_name       = azurerm_resource_group.main.name
  network_security_group_id = azurerm_network_security_group.dmz.id
  storage_account_id        = azurerm_storage_account.flow_logs[0].id
  enabled                   = true
  version                   = 2

  retention_policy {
    enabled = true
    days    = 7
  }

  traffic_analytics {
    enabled               = var.enable_traffic_analytics
    workspace_id          = azurerm_log_analytics_workspace.main.workspace_id
    workspace_region      = azurerm_log_analytics_workspace.main.location
    workspace_resource_id = azurerm_log_analytics_workspace.main[0].id
    interval_in_minutes   = 10
  }

  tags = local.common_tags
}

# NSG Flow Logs for Internal Subnet
resource "azurerm_network_watcher_flow_log" "internal" {
  count = var.enable_monitoring ? 1 : 0
  count                     = var.enable_nsg_flow_logs ? 1 : 0
  name                      = "nwfl-internal-${local.resource_suffix}"
  network_watcher_name      = azurerm_network_watcher.main[0].name
  resource_group_name       = azurerm_resource_group.main.name
  network_security_group_id = azurerm_network_security_group.internal.id
  storage_account_id        = azurerm_storage_account.flow_logs[0].id
  enabled                   = true
  version                   = 2

  retention_policy {
    enabled = true
    days    = 7
  }

  traffic_analytics {
    enabled               = var.enable_traffic_analytics
    workspace_id          = azurerm_log_analytics_workspace.main.workspace_id
    workspace_region      = azurerm_log_analytics_workspace.main.location
    workspace_resource_id = azurerm_log_analytics_workspace.main[0].id
    interval_in_minutes   = 10
  }

  tags = local.common_tags
}

# Diagnostic Settings for VPN Gateway
resource "azurerm_monitor_diagnostic_setting" "vpn_gateway" {
  count = var.enable_monitoring ? 1 : 0
  count                      = var.enable_diagnostic_settings ? 1 : 0
  name                       = "diag-vpngw-${local.resource_suffix}"
  target_resource_id         = azurerm_virtual_network_gateway.vpn.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  dynamic "enabled_log" {
    for_each = var.diagnostic_log_categories
    content {
      category = enabled_log.value
    }
  }

  dynamic "metric" {
    for_each = var.diagnostic_metric_categories
    content {
      category = metric.value
      enabled  = true
    }
  }
}

# Diagnostic Settings for Azure Firewall
resource "azurerm_monitor_diagnostic_setting" "firewall" {
  count = var.enable_monitoring ? 1 : 0
  count                      = var.enable_diagnostic_settings ? 1 : 0
  name                       = "diag-afw-${local.resource_suffix}"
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

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Diagnostic Settings for Azure Bastion
resource "azurerm_monitor_diagnostic_setting" "bastion" {
  count = var.enable_monitoring ? 1 : 0
  count                      = var.enable_bastion && var.enable_diagnostic_settings ? 1 : 0
  name                       = "diag-bas-${local.resource_suffix}"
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

# Diagnostic Settings for Virtual Network
resource "azurerm_monitor_diagnostic_setting" "vnet" {
  count = var.enable_monitoring ? 1 : 0
  count                      = var.enable_diagnostic_settings ? 1 : 0
  name                       = "diag-vnet-${local.resource_suffix}"
  target_resource_id         = azurerm_virtual_network.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "VMProtectionAlerts"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Metric Alert for VPN Gateway Tunnel Down
resource "azurerm_monitor_metric_alert" "vpn_tunnel_down" {
  count = var.enable_monitoring ? 1 : 0
  name                = "alert-vpn-tunnel-down-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_virtual_network_gateway.vpn.id]
  description         = "Alert when VPN tunnel is down"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Network/virtualNetworkGateways"
    metric_name      = "TunnelAverageBandwidth"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 1
  }

  tags = local.common_tags
}

# Metric Alert for Firewall Health
resource "azurerm_monitor_metric_alert" "firewall_health" {
  count = var.enable_monitoring ? 1 : 0
  name                = "alert-firewall-health-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_firewall.main.id]
  description         = "Alert when firewall health is degraded"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Network/azureFirewalls"
    metric_name      = "FirewallHealth"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 90
  }

  tags = local.common_tags
}

# Metric Alert for High SNAT Port Utilization
resource "azurerm_monitor_metric_alert" "snat_port_utilization" {
  count = var.enable_monitoring ? 1 : 0
  name                = "alert-snat-utilization-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_firewall.main.id]
  description         = "Alert when SNAT port utilization is high"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.Network/azureFirewalls"
    metric_name      = "SNATPortUtilization"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  tags = local.common_tags
}