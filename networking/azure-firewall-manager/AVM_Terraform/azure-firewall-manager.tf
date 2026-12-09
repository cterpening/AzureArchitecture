# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "policy_main" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm"
  version = "0.4.0"

  name                                     = "fwpol-${var.environment}"
  location                                 = azurerm_resource_group.main.location
  tags                                     = local.tags
  resource_group_name                      = azurerm_resource_group.main.name
  firewall_policy_sku                      = "Premium"
  firewall_policy_threat_intelligence_mode = "Alert"
  firewall_policy_insights = var.enable_monitoring ? {

    enabled                            = true
    default_log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  } : null
  enable_telemetry = false
}
