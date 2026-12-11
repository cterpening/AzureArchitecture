# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_data_factory" "main" {
  name                   = coalesce(var.factory_name, "adf-${var.environment}")
  public_network_enabled = var.private_finance == null
  resource_group_name    = azurerm_resource_group.main.name
  location               = azurerm_resource_group.main.location

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}