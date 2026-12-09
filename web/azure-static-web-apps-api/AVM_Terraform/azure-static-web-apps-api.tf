# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "site_main" {
  source  = "Azure/avm-res-web-staticsite/azurerm"
  version = "0.7.0"

  name                = "swa-api-${var.environment}"
  location            = "eastus2"
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  sku_tier            = "Standard"
  sku_size            = "Standard"
  enable_telemetry    = false
}
