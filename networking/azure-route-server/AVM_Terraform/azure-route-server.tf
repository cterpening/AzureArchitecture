# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-routeserver-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "routeserver" {
  name                 = "RouteServerSubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/27"]
}



module "router_main" {
  source  = "Azure/avm-ptn-network-routeserver/azurerm"
  version = "0.1.6"

  name                            = "rs-${var.environment}"
  location                        = azurerm_resource_group.main.location
  tags                            = local.tags
  resource_group_name             = azurerm_resource_group.main.name
  resource_group_resource_id      = azurerm_resource_group.main.id
  route_server_subnet_resource_id = azurerm_subnet.routeserver.id
  enable_branch_to_branch         = true
  routeserver_public_ip_config    = { name = "pip-routeserver-${var.environment}", allocation_method = "Static", sku = "Standard", tags = local.tags, zones = [] }
  enable_telemetry                = false
}
