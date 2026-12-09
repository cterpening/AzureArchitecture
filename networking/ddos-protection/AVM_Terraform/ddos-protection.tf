# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

module "protection_main" {
  source  = "Azure/avm-res-network-ddosprotectionplan/azurerm"
  version = "0.4.0"

  name             = "ddos-${var.project_name}-${local.resource_suffix}"
  location         = azurerm_resource_group.main.location
  tags             = local.common_tags
  parent_id        = azurerm_resource_group.main.id
  enable_telemetry = false
}

resource "azurerm_virtual_network" "protected" {
  name                = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_cidr]
  tags                = local.common_tags

  ddos_protection_plan {
    id     = module.protection_main.resource_id
    enable = true
  }
}

resource "azurerm_subnet" "web" {
  name                 = "snet-web"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.protected.name
  address_prefixes     = [var.web_subnet_cidr]
}

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.protected.name
  address_prefixes     = [var.app_subnet_cidr]
}

resource "azurerm_public_ip" "web" {
  name                = "pip-web-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}
