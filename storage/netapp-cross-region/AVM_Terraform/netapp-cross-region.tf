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

module "netapp_primary" {
  source  = "Azure/avm-res-netapp-netappaccount/azurerm"
  version = "0.4.0"

  name                = "anf-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
}

resource "azurerm_netapp_pool" "primary" {
  name                = "pool-primary-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  account_name        = module.netapp_primary.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}

module "netapp_secondary" {
  source  = "Azure/avm-res-netapp-netappaccount/azurerm"
  version = "0.4.0"

  name                = "anf-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
}

resource "azurerm_netapp_pool" "secondary" {
  name                = "pool-secondary-${var.environment}"
  resource_group_name = azurerm_resource_group.secondary.name
  location            = azurerm_resource_group.secondary.location
  account_name        = module.netapp_secondary.name
  service_level       = "Premium"
  size_in_tb          = 4
  tags                = local.tags
}
