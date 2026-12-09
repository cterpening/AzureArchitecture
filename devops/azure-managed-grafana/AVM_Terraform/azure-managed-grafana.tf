# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "grafana" {
  source  = "Azure/avm-res-dashboard-grafana/azurerm"
  version = "0.1.0"

  name                              = "grafana-${var.environment}"
  location                          = azurerm_resource_group.main.location
  api_key_enabled                   = true
  deterministic_outbound_ip_enabled = true
  public_network_access_enabled     = true
  tags                              = local.tags
  parent_id                         = azurerm_resource_group.main.id
  managed_identities = {
    system_assigned = true
  }
  grafana_major_version   = "9"
  sku                     = "Standard"
  zone_redundancy_enabled = false
  enable_telemetry        = var.enable_avm_telemetry
}

resource "azurerm_monitor_workspace" "main" {
  name                = "amw-grafana-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}
