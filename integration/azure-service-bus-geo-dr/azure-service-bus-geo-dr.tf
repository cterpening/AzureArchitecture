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
  location = "westus2"
  tags     = local.tags
}

resource "azurerm_servicebus_namespace" "primary" {
  name                = "sbns-primary-${local.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  sku                 = "Premium"
  capacity            = 1
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_namespace" "secondary" {
  name                = "sbns-secondary-${local.environment}"
  location            = azurerm_resource_group.secondary.location
  resource_group_name = azurerm_resource_group.secondary.name
  sku                 = "Premium"
  capacity            = 1
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_namespace_disaster_recovery_config" "main" {
  name                 = "sbdr-${local.environment}"
  primary_namespace_id = azurerm_servicebus_namespace.primary.id
  partner_namespace_id = azurerm_servicebus_namespace.secondary.id
}