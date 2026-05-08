# Application Gateway
resource "azurerm_application_gateway" "main" {
  name                = local.app_gateway_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  sku {
    name     = var.app_gateway_sku_name
    tier     = var.app_gateway_sku_tier
    capacity = var.app_gateway_capacity
  }

  gateway_ip_configuration {
    name      = "appgw-ip-config"
    subnet_id = azurerm_subnet.app_gateway.id
  }

  frontend_port {
    name = "frontend-http-port"
    port = 80
  }

  frontend_port {
    name = "frontend-https-port"
    port = 443
  }

  frontend_ip_configuration {
    name                 = "appgw-frontend-ip"
    public_ip_address_id = azurerm_public_ip.app_gateway.id
  }

  backend_address_pool {
    name  = "apim-backend-pool"
    fqdns = [azurerm_api_management.main.gateway_url]
  }

  backend_http_settings {
    name                  = "apim-backend-settings"
    cookie_based_affinity = "Disabled"
    port                  = 443
    protocol              = "Https"
    request_timeout       = 30
    pick_host_name_from_backend_address = true
  }

  http_listener {
    name                           = "http-listener"
    frontend_ip_configuration_name = "appgw-frontend-ip"
    frontend_port_name             = "frontend-http-port"
    protocol                       = "Http"
  }

  http_listener {
    name                           = "https-listener"
    frontend_ip_configuration_name = "appgw-frontend-ip"
    frontend_port_name             = "frontend-https-port"
    protocol                       = "Https"
    ssl_certificate_id             = azurerm_application_gateway.main.id
  }

  request_routing_rule {
    name               = "http-routing-rule"
    rule_type          = "Basic"
    http_listener_name = "http-listener"
    backend_address_pool_name  = "apim-backend-pool"
    backend_http_settings_name = "apim-backend-settings"
  }

  request_routing_rule {
    name               = "https-routing-rule"
    rule_type          = "Basic"
    http_listener_name = "https-listener"
    backend_address_pool_name  = "apim-backend-pool"
    backend_http_settings_name = "apim-backend-settings"
  }

  waf_configuration {
    enabled          = true
    firewall_mode    = var.waf_mode
    rule_set_type    = "OWASP"
    rule_set_version = "3.2"
    file_upload_limit_mb = 100
    max_request_body_size_kb = 128
  }

  tags = local.common_tags
}
