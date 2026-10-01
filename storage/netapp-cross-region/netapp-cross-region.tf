# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = local.resource_group_name
  location = var.secondary_location
  tags     = local.tags
}

resource "azurerm_netapp_account" "primary" {
  name                = "anf-primary-${local.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
}

resource "azurerm_netapp_pool" "primary" {
  name                = "pool-primary-${local.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  account_name        = azurerm_netapp_account.primary.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}

resource "azurerm_netapp_account" "secondary" {
  name                = "anf-secondary-${local.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  tags                = local.tags
}

resource "azurerm_netapp_pool" "secondary" {
  name                = "pool-secondary-${local.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  account_name        = azurerm_netapp_account.secondary.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}