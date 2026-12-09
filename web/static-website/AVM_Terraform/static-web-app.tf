# Static Web App
module "site_main" {
  source  = "Azure/avm-res-web-staticsite/azurerm"
  version = "0.7.0"

  name                = "${var.resource_prefix}-swa-${random_string.suffix.result}"
  location            = var.swa_location
  tags                = var.tags
  resource_group_name = azurerm_resource_group.main.name
  sku_tier            = var.sku_tier
  sku_size            = var.sku_size
  enable_telemetry    = false
}

# Custom Domain (Optional)
resource "azurerm_static_web_app_custom_domain" "main" {
  count             = var.custom_domain != "" ? 1 : 0
  static_web_app_id = nonsensitive(module.site_main.resource_id)
  domain_name       = var.custom_domain
  validation_type   = "cname-delegation"
}
