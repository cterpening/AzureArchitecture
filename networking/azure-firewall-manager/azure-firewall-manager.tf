# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_firewall_policy" "main" {
  name                = "fwpol-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Premium"
  tags                = local.tags

  threat_intelligence_mode = "Alert"

  dynamic "insights" {
    for_each = var.enable_monitoring ? [1] : []
    content {
      enabled                            = true
      default_log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id
    }
  }
}