# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_spring_cloud_service" "main" {
  name                = "spring-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku_name            = "B0"
  tags                = local.tags
}

resource "azurerm_spring_cloud_app" "main" {
  name                = "app-main"
  resource_group_name = azurerm_resource_group.main.name
  service_name        = azurerm_spring_cloud_service.main.name

  identity {
    type = "SystemAssigned"
  }
}