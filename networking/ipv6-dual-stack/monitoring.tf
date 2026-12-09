resource "azurerm_log_analytics_workspace" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${local.prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "network" {
  for_each                   = var.enable_monitoring ? local.networks : {}
  name                       = "network-diagnostics"
  target_resource_id         = azurerm_virtual_network.network[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
  enabled_log { category = "VMProtectionAlerts" }
}

resource "azurerm_monitor_diagnostic_setting" "security" {
  for_each                   = var.enable_monitoring ? local.networks : {}
  name                       = "security-diagnostics"
  target_resource_id         = azurerm_network_security_group.subnet[each.key].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
  enabled_log { category = "NetworkSecurityGroupEvent" }
  enabled_log { category = "NetworkSecurityGroupRuleCounter" }
}
