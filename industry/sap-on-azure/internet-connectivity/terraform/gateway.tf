resource "azurerm_public_ip" "gateway" {
  name                = "${local.e.name}-waf"
  resource_group_name = local.e.hub_resource_group
  location            = local.e.region
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.tags
}
resource "azurerm_user_assigned_identity" "gateway" {
  name                = "${local.e.name}-gateway"
  resource_group_name = local.e.hub_resource_group
  location            = local.e.region
  tags                = local.tags
}
resource "azurerm_role_assignment" "certificate" {
  scope                = local.e.secret_resource_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.gateway.principal_id
  principal_type       = "ServicePrincipal"
}
resource "azurerm_web_application_firewall_policy" "sap" {
  name                = "${local.e.name}-fiori"
  resource_group_name = local.e.hub_resource_group
  location            = local.e.region
  tags                = local.tags
  policy_settings {
    enabled            = true
    mode               = "Prevention"
    request_body_check = true
  }
  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }
  }
  custom_rules {
    name      = "RestrictDispatcherAdministration"
    priority  = 10
    rule_type = "MatchRule"
    action    = "Block"
    match_conditions {
      match_variables { variable_name = "RequestUri" }
      operator     = "BeginsWith"
      transforms   = ["Lowercase"]
      match_values = ["/sap/wdisp/admin"]
    }
  }
}
resource "azurerm_application_gateway" "sap" {
  name                = "${local.e.name}-gateway"
  resource_group_name = local.e.hub_resource_group
  location            = local.e.region
  zones               = ["1", "2", "3"]
  tags                = local.tags
  firewall_policy_id  = azurerm_web_application_firewall_policy.sap.id
  http2_enabled       = true
  sku {
    name = "WAF_v2"
    tier = "WAF_v2"
  }
  autoscale_configuration {
    min_capacity = 2
    max_capacity = 8
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.gateway.id]
  }
  ssl_policy {
    policy_type = "Predefined"
    policy_name = "AppGwSslPolicy20220101S"
  }
  ssl_certificate {
    name                = "sap-tls"
    key_vault_secret_id = local.e.secret_uri
  }
  trusted_root_certificate {
    name = "sap-dispatcher-ca"
    data = var.backend_ca_der_base64
  }
  gateway_ip_configuration {
    name      = "hub"
    subnet_id = data.azurerm_subnet.gateway.id
  }
  frontend_port {
    name = "https"
    port = 443
  }
  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.gateway.id
  }
  backend_address_pool {
    name         = "dispatchers"
    ip_addresses = local.e.dispatcher_ips
  }
  probe {
    name                = "sap-ping"
    protocol            = "Https"
    host                = local.e.hostname
    path                = "/sap/public/ping"
    interval            = 30
    timeout             = 15
    unhealthy_threshold = 3
    match { status_code = ["200-299"] }
  }
  backend_http_settings {
    name                           = "reencrypt"
    protocol                       = "Https"
    port                           = 443
    cookie_based_affinity          = "Disabled"
    host_name                      = local.e.hostname
    probe_name                     = "sap-ping"
    trusted_root_certificate_names = ["sap-dispatcher-ca"]
    request_timeout                = 60
  }
  http_listener {
    name                           = "fiori"
    frontend_ip_configuration_name = "public"
    frontend_port_name             = "https"
    protocol                       = "Https"
    ssl_certificate_name           = "sap-tls"
    host_name                      = local.e.hostname
    require_sni                    = true
  }
  request_routing_rule {
    name                       = "fiori"
    rule_type                  = "Basic"
    http_listener_name         = "fiori"
    backend_address_pool_name  = "dispatchers"
    backend_http_settings_name = "reencrypt"
    priority                   = 100
  }
  depends_on = [azurerm_role_assignment.certificate]
}
resource "azurerm_monitor_diagnostic_setting" "gateway" {
  name                       = "sap-gateway"
  target_resource_id         = azurerm_application_gateway.sap.id
  log_analytics_workspace_id = local.e.workspace_id
  enabled_log { category_group = "allLogs" }
  enabled_metric { category = "AllMetrics" }
}
output "gateway_ip" { value = azurerm_public_ip.gateway.ip_address }
