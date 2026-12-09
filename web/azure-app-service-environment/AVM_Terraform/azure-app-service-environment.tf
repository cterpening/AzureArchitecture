# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-ase-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.30.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "ase" {
  name                 = "snet-ase"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.30.0.0/24"]

  delegation {
    name = "ase-delegation"
    service_delegation {
      name = "Microsoft.Web/hostingEnvironments"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
}

module "environment_main" {
  source  = "Azure/avm-res-web-hostingenvironment/azurerm"
  version = "2.1.0"

  name                         = "ase-${var.environment}"
  tags                         = local.tags
  parent_id                    = azurerm_resource_group.main.id
  location                     = azurerm_resource_group.main.location
  zone_redundancy_enabled      = false
  internal_encryption_enabled  = false
  internal_load_balancing_mode = "Web, Publishing"
  subnet_id                    = azurerm_subnet.ase.id
  enable_telemetry             = false
}

resource "azurerm_service_plan" "main" {
  name                       = "asp-ase-${var.environment}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  os_type                    = "Linux"
  sku_name                   = "I1v2"
  app_service_environment_id = module.environment_main.resource_id
  tags                       = local.tags
}
