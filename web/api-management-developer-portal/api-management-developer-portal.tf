# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_api_management" "main" {
  name                = "apim-portal-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  publisher_name      = "Contoso API Team"
  publisher_email     = var.owner
  sku_name            = "Developer_1"

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}