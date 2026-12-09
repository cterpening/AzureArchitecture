
resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/8"]
  tags                = local.tags
}

resource "azurerm_subnet" "aks" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.240.0.0/16"]
}

resource "azurerm_subnet" "agw" {
  name                 = "snet-agw"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.2.0.0/16"]
}

resource "azurerm_public_ip" "agw" {
  name                = local.pip_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

module "gateway_main" {
  source  = "Azure/avm-res-network-applicationgateway/azurerm"
  version = "0.6.0"

  name      = local.agw_name
  location  = azurerm_resource_group.main.location
  tags      = local.tags
  parent_id = azurerm_resource_group.main.id
  sku = {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = 2
  }
  web_application_firewall_configuration = {
    enabled          = true
    firewall_mode    = "Detection"
    rule_set_type    = "OWASP"
    rule_set_version = "3.2"
  }
  backend_address_pools = [{
    name = "aks-backend-pool"
  }]
  backend_http_settings_collection = [{
    name                  = "aks-http-settings"
    cookie_based_affinity = "Disabled"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 60
  }]
  frontend_ip_configurations = [{
    name              = "frontend-public"
    public_ip_address = { id = azurerm_public_ip.agw.id }
  }]
  frontend_ports = [{
    name = "port-80"
    port = 80
  }]
  gateway_ip_configurations = [{
    name   = "gateway-ip-config"
    subnet = { id = azurerm_subnet.agw.id }
  }]
  http_listeners = [{
    name                      = "aks-listener"
    frontend_ip_configuration = { frontend_ip_configuration_key = "frontend-public" }
    frontend_port             = { frontend_port_key = "port-80" }
    protocol                  = "Http"
  }]
  request_routing_rules = [{
    name                  = "aks-routing-rule"
    rule_type             = "Basic"
    http_listener         = { http_listener_key = "aks-listener" }
    backend_address_pool  = { backend_address_pool_key = "aks-backend-pool" }
    backend_http_settings = { backend_http_settings_key = "aks-http-settings" }
    priority              = 100
  }]
  enable_telemetry = false
}

resource "azurerm_kubernetes_cluster" "main" {
  name                = local.aks_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = local.aks_name
  tags                = local.tags

  default_node_pool {
    name           = "system"
    node_count     = var.node_count
    vm_size        = "Standard_D2s_v3"
    vnet_subnet_id = azurerm_subnet.aks.id
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin = "azure"
  }

  ingress_application_gateway {
    gateway_id = module.gateway_main.resource_id
  }
}
