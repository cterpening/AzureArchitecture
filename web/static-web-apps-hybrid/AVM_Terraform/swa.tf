
module "site_main" {
  source  = "Azure/avm-res-web-staticsite/azurerm"
  version = "0.7.0"

  name                = local.swa_name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  sku_tier            = var.sku_tier
  sku_size            = var.sku_tier
  enable_telemetry    = false
}
