# ---------------------------------------------------------------------------
# Azure DDoS Network Protection Plan (conditional)
# ---------------------------------------------------------------------------

resource "azurerm_network_ddos_protection_plan" "main" {
  count               = var.enable_ddos_protection ? 1 : 0
  name                = local.ddos_plan_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}
