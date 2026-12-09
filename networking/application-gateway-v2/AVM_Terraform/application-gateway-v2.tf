# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-appgw-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "appgw" {
  name                 = "snet-appgw"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "appgw" {
  name                = "pip-appgw-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_web_application_firewall_policy" "main" {
  name                = "appgw-${var.environment}-waf"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags

  policy_settings {
    enabled                     = true
    mode                        = "Prevention"
    request_body_check          = true
    max_request_body_size_in_kb = 128
    file_upload_limit_in_mb     = 100
  }

  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }
  }
}

module "gateway_main" {
  source  = "Azure/avm-res-network-applicationgateway/azurerm"
  version = "0.6.0"

  name      = "appgw-${var.environment}"
  location  = azurerm_resource_group.main.location
  tags      = local.tags
  parent_id = azurerm_resource_group.main.id
  sku = {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = 2
  }
  firewall_policy = { id = azurerm_web_application_firewall_policy.main.id }
  backend_address_pools = [{
    name = "backend-pool"
  }]
  backend_http_settings_collection = [{
    name                  = "http-settings"
    cookie_based_affinity = "Disabled"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 30
  }]
  frontend_ip_configurations = [{
    name              = "frontend-public"
    public_ip_address = { id = azurerm_public_ip.appgw.id }
  }]
  frontend_ports = [{
    name = "port-80"
    port = 80
  }]
  gateway_ip_configurations = [{
    name   = "appGatewayIpConfig"
    subnet = { id = azurerm_subnet.appgw.id }
  }]
  http_listeners = [{
    name                      = "http-listener"
    frontend_ip_configuration = { frontend_ip_configuration_key = "frontend-public" }
    frontend_port             = { frontend_port_key = "port-80" }
    protocol                  = "Http"
  }]
  request_routing_rules = [{
    name                  = "routing-rule"
    rule_type             = "Basic"
    http_listener         = { http_listener_key = "http-listener" }
    backend_address_pool  = { backend_address_pool_key = "backend-pool" }
    backend_http_settings = { backend_http_settings_key = "http-settings" }
    priority              = 100
  }]
  enable_telemetry = false
}
