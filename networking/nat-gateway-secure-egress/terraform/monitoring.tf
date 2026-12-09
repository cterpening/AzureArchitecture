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

resource "azurerm_user_assigned_identity" "main" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "id-nat-gateway-secure-egress"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
}

# The Standard NAT gateway exposes platform metrics without diagnostic-settings export. Flow logs require a StandardV2 NAT gateway.
# Record Bastion access for the private Windows workload.
resource "azurerm_monitor_diagnostic_setting" "windows_bastion" {
  count                          = var.enable_windows_vm && var.enable_monitoring ? 1 : 0
  name                           = "windows-bastion-audit"
  target_resource_id             = azurerm_bastion_host.main.id
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.main[0].id
  log_analytics_destination_type = "Dedicated"

  enabled_log {
    category = "BastionAuditLogs"
  }
}
