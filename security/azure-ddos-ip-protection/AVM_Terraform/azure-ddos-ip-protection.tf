# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "ddos_main" {
  source  = "Azure/avm-res-network-ddosprotectionplan/azurerm"
  version = "0.4.0"

  name             = "ddos-plan-${var.environment}"
  location         = azurerm_resource_group.main.location
  tags             = local.tags
  enable_telemetry = var.enable_avm_telemetry
  parent_id        = azurerm_resource_group.main.id
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-ddos-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.10.0.0/16"]
  tags                = local.tags

  ddos_protection_plan {
    id     = module.ddos_main.resource_id
    enable = true
  }
}

resource "azurerm_subnet" "public" {
  name                 = "snet-public"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.10.1.0/24"]
}
