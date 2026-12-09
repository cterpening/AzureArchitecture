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

resource "azurerm_lb" "main" {
  name                = local.lb_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"
  tags                = local.tags

  frontend_ip_configuration {
    name                          = "frontend"
    subnet_id                     = azurerm_subnet.provider.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_private_link_service" "main" {
  name                = local.pls_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  auto_approval_subscription_ids              = []
  visibility_subscription_ids                 = []
  load_balancer_frontend_ip_configuration_ids = [azurerm_lb.main.frontend_ip_configuration[0].id]

  nat_ip_configuration {
    name                       = "nat-primary"
    private_ip_address_version = "IPv4"
    subnet_id                  = azurerm_subnet.provider.id
    primary                    = true
  }
}
