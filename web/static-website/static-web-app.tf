# Static Web App
resource "azurerm_static_web_app" "main" {
  name                = "${var.resource_prefix}-swa-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.swa_location
  sku_tier            = var.sku_tier
  sku_size            = var.sku_size

  tags = var.tags
}

# Custom Domain (Optional)
resource "azurerm_static_web_app_custom_domain" "main" {
  count               = var.custom_domain != "" ? 1 : 0
  static_web_app_id   = azurerm_static_web_app.main.id
  domain_name         = var.custom_domain
  validation_type     = "cname-delegation"
}