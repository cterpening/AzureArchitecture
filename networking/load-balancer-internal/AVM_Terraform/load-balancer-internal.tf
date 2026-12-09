# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-ilb-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "backend" {
  name                 = "snet-backend"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

module "lb_main" {
  source  = "Azure/avm-res-network-loadbalancer/azurerm"
  version = "0.5.0"

  name                = "ilb-${var.environment}"
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  frontend_ip_configurations = {
    ip0 = {
      name                                   = "frontend"
      frontend_private_ip_subnet_resource_id = azurerm_subnet.backend.id
      frontend_private_ip_address_allocation = "Dynamic"
    }
  }
  sku              = "Standard"
  enable_telemetry = false
}

data "azurerm_lb" "main_export" {
  name                = module.lb_main.name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_lb_backend_address_pool" "main" {
  name            = "backend-pool"
  loadbalancer_id = module.lb_main.resource_id
}

resource "azurerm_lb_probe" "main" {
  name            = "health-probe"
  loadbalancer_id = module.lb_main.resource_id
  protocol        = "Tcp"
  port            = 80
}

resource "azurerm_lb_rule" "main" {
  name                           = "lb-rule-80"
  loadbalancer_id                = module.lb_main.resource_id
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.main.id]
  probe_id                       = azurerm_lb_probe.main.id
}
