# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "manager_main" {
  source  = "Azure/avm-res-network-networkmanager/azurerm"
  version = "0.4.0"

  name                = "vnm-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  network_manager_scope = {
    subscription_ids = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  }
  network_manager_scope_accesses = ["Connectivity", "SecurityAdmin"]
  description                    = "Virtual Network Manager for ${var.environment}"
  enable_telemetry               = false
}
