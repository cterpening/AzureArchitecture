resource "azurerm_web_application_firewall_policy" "regional" {
  name                = "waf-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  policy_settings {
    enabled = true
    mode    = "Prevention"
  }
  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }
  }
  tags = local.tags
}
resource "azurerm_application_gateway" "regional" {
  zones               = local.zones
  name                = "gw-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
  firewall_policy_id  = azurerm_web_application_firewall_policy.regional.id
  sku {
    name = "WAF_v2"
    tier = "WAF_v2"
  }
  autoscale_configuration {
    min_capacity = 2
    max_capacity = 10
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [var.certificate_identity_id]
  }
  ssl_certificate {
    name                = "listener"
    key_vault_secret_id = var.certificate_secret_uri
  }
  gateway_ip_configuration {
    name      = "gateway"
    subnet_id = azurerm_subnet.main["gateway"].id
  }
  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.main["gateway"].id
  }
  frontend_port {
    name = "tls"
    port = 443
  }
  http_listener {
    name                           = "https"
    frontend_ip_configuration_name = "public"
    frontend_port_name             = "tls"
    protocol                       = "Https"
    host_name                      = var.listener_host
    ssl_certificate_name           = "listener"
  }
  backend_address_pool {
    name  = "app"
    fqdns = [azurerm_linux_web_app.app["web"].default_hostname]
  }
  backend_address_pool { name = "sink" }
  dynamic "backend_address_pool" {
    for_each = local.expense_public_origins
    content {
      name  = "expenses"
      fqdns = [backend_address_pool.value]
    }
  }
  probe {
    name                                      = "readiness"
    protocol                                  = "Https"
    pick_host_name_from_backend_http_settings = true
    path                                      = "/health"
    interval                                  = 30
    timeout                                   = 10
    unhealthy_threshold                       = 3
    match { status_code = ["200"] }
  }
  backend_http_settings {
    name                                = "app"
    cookie_based_affinity               = "Disabled"
    port                                = 443
    protocol                            = "Https"
    pick_host_name_from_backend_address = true
    probe_name                          = "readiness"
    request_timeout                     = 30
  }
  url_path_map {
    name                               = "public-paths"
    default_backend_address_pool_name  = "sink"
    default_backend_http_settings_name = "app"
    path_rule {
      name                       = "external-only"
      paths                      = ["/catalog"]
      backend_address_pool_name  = "app"
      backend_http_settings_name = "app"
    }
    dynamic "path_rule" {
      for_each = local.expenses_enabled ? [1] : []
      content {
        name                       = "expenses"
        paths                      = ["/expenses", "/expenses/*"]
        backend_address_pool_name  = "expenses"
        backend_http_settings_name = "app"
      }
    }
  }
  request_routing_rule {
    name               = "public"
    rule_type          = "PathBasedRouting"
    http_listener_name = "https"
    url_path_map_name  = "public-paths"
    priority           = 100
  }
  depends_on = [azurerm_private_dns_a_record.ase, azurerm_private_dns_zone_virtual_network_link.ase]
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "services" {
  for_each = {
    gateway  = azurerm_application_gateway.regional.id
    ase      = azurerm_app_service_environment_v3.main.id
    firewall = azurerm_firewall.egress.id
    cosmos   = azurerm_cosmosdb_account.data.id
  }
  name                       = "workload-logs"
  target_resource_id         = each.value
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category_group = "allLogs" }
}
