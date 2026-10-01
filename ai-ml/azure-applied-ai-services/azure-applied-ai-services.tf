# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_cognitive_account" "language" {
  name                  = "lang-${local.environment}"
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  kind                  = "TextAnalytics"
  sku_name              = "S"
  custom_subdomain_name = "lang-${local.environment}"
  tags                  = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cognitive_account" "vision" {
  name                  = "vision-${local.environment}"
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  kind                  = "ComputerVision"
  sku_name              = "S1"
  custom_subdomain_name = "vision-${local.environment}"
  tags                  = local.tags

  identity {
    type = "SystemAssigned"
  }
}