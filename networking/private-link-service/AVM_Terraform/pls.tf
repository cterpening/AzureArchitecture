resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "provider" {
  name                 = "snet-provider"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]

  private_link_service_network_policies_enabled = false
}

module "lb_main" {
  source  = "Azure/avm-res-network-loadbalancer/azurerm"
  version = "0.5.0"

  name                = local.lb_name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  resource_group_name = azurerm_resource_group.main.name
  frontend_ip_configurations = {
    ip0 = {
      name                                   = "frontend"
      frontend_private_ip_subnet_resource_id = azurerm_subnet.provider.id
      frontend_private_ip_address_allocation = "Dynamic"
    }
  }
  sku              = "Standard"
  enable_telemetry = false
}


resource "azurerm_private_link_service" "main" {
  name                = local.pls_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  auto_approval_subscription_ids              = []
  visibility_subscription_ids                 = []
  load_balancer_frontend_ip_configuration_ids = [module.lb_main.resource.frontend_ip_configuration[0].id]

  nat_ip_configuration {
    name                       = "nat-primary"
    private_ip_address_version = "IPv4"
    subnet_id                  = azurerm_subnet.provider.id
    primary                    = true
  }
}
