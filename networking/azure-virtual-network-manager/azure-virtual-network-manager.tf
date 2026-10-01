# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_network_manager" "main" {
  name                = "vnm-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  scope {
    subscription_ids = ["/subscriptions/${data.azurerm_client_config.current.subscription_id}"]
  }

  scope_accesses = ["Connectivity", "SecurityAdmin"]
  description    = "Virtual Network Manager for ${local.environment}"

  tags = local.tags
}