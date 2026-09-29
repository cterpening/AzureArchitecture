resource "azurerm_dev_center" "main" {
  name                = local.devcenter_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_dev_center_project" "main" {
  name                = local.project_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  dev_center_id       = azurerm_dev_center.main.id
  tags                = local.tags
}
