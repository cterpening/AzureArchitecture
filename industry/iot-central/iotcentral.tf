resource "azurerm_iotcentral_application" "main" {
  name                = local.app_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sub_domain          = var.subdomain
  display_name        = var.display_name
  sku                 = var.sku
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}
