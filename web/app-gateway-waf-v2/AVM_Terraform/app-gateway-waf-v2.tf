# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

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

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_cidr]
  tags                = local.common_tags
}

resource "azurerm_subnet" "agw" {
  name                 = "snet-agw"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.agw_subnet_cidr]
}

resource "azurerm_public_ip" "agw" {
  name                = "pip-agw-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_web_application_firewall_policy" "main" {
  name                = "agw-${var.project_name}-${local.resource_suffix}-waf"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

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

  name               = "agw-${var.project_name}-${local.resource_suffix}"
  location           = azurerm_resource_group.main.location
  tags               = local.common_tags
  parent_id          = azurerm_resource_group.main.id
  managed_identities = { user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id] }
  sku = {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = var.capacity
  }
  firewall_policy = { id = azurerm_web_application_firewall_policy.main.id }
  backend_address_pools = [{
    name = local.backend_pool_name
  }]
  backend_http_settings_collection = [{
    name                  = local.backend_http_settings_name
    cookie_based_affinity = "Disabled"
    port                  = 443
    protocol              = "Https"
    request_timeout       = 60
  }]
  frontend_ip_configurations = [{
    name              = local.frontend_ip_config_name
    public_ip_address = { id = azurerm_public_ip.agw.id }
  }]
  frontend_ports = [{
    name = local.frontend_port_http_name
    port = 80
    }, {
    name = local.frontend_port_https_name
    port = 443
  }]
  gateway_ip_configurations = [{
    name   = local.gateway_ip_config_name
    subnet = { id = azurerm_subnet.agw.id }
  }]
  http_listeners = [{
    name                      = local.http_listener_name
    frontend_ip_configuration = { frontend_ip_configuration_key = local.frontend_ip_config_name }
    frontend_port             = { frontend_port_key = local.frontend_port_http_name }
    protocol                  = "Http"
  }]
  request_routing_rules = [{
    name                  = local.request_routing_rule_name
    priority              = 100
    rule_type             = "Basic"
    http_listener         = { http_listener_key = local.http_listener_name }
    backend_address_pool  = { backend_address_pool_key = local.backend_pool_name }
    backend_http_settings = { backend_http_settings_key = local.backend_http_settings_name }
  }]
  enable_telemetry = false
}
