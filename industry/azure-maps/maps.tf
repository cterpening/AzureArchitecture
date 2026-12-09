resource "azurerm_maps_account" "main" {
  name                = local.account_name
  resource_group_name = azurerm_resource_group.main.name
  location            = "global"
  sku_name            = var.maps_sku
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}
