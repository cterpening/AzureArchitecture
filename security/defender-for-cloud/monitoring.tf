# ---------------------------------------------------------------------------
# Optional CAF monitoring — set enable_monitoring = false to skip
# ---------------------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "law" {
  count               = var.enable_monitoring ? 1 : 0
  name                = "law-${local.prefix}-security"
  location            = local.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

# Defender pricing objects configure subscription plans. Export security events through Defender continuous export.