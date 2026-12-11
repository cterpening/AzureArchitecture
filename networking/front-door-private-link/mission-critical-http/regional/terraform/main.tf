terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,35}[a-z0-9]$", var.name))
    error_message = "Use a globally unique DNS label of 4–37 characters."
  }
}
variable "location" { type = string }
variable "listener_host" { type = string }
variable "certificate_identity_id" {
  type        = string
  description = "Existing regional user-assigned identity with get access to the listener certificate secret."
}
variable "certificate_secret_uri" {
  type = string
  validation {
    condition     = can(regex("^https://[a-z0-9-]+[.]vault[.]azure[.]net/secrets/[a-zA-Z0-9-]+/?$", var.certificate_secret_uri))
    error_message = "Use a versionless Key Vault HTTPS secret URI."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment        = "dev"
    Workload           = "mission-critical-http"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
  startup = "printf '%s' '${filebase64("${path.module}/../../../../front-door-waf/regional-private-origins/origin.cjs")}' | base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs"
}
resource "azurerm_resource_group" "stamp" {
  name     = "rg-mc-${var.name}"
  location = var.location
  tags     = local.tags
}
resource "azurerm_service_plan" "stamp" {
  name                = "plan-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = local.tags
}
resource "azurerm_linux_web_app" "stamp" {
  name                          = "app-${var.name}"
  resource_group_name           = azurerm_resource_group.stamp.name
  location                      = var.location
  service_plan_id               = azurerm_service_plan.stamp.id
  https_only                    = true
  public_network_access_enabled = false
  client_affinity_enabled       = false
  identity { type = "SystemAssigned" }
  site_config {
    always_on        = true
    app_command_line = local.startup
    application_stack { node_version = "24-lts" }
  }
  app_settings = { ORIGIN_ROLE = var.name, DEPLOYMENT_REGION = var.location, ORIGIN_READY = "true" }
  tags         = local.tags
}

resource "azurerm_virtual_network" "stamp" {
  name                = "vnet-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  address_space       = ["10.24.0.0/20"]
  tags                = local.tags
}
resource "azurerm_subnet" "stamp" {
  for_each             = { gateway = "10.24.0.0/24", origins = "10.24.1.0/24" }
  name                 = each.key
  resource_group_name  = azurerm_resource_group.stamp.name
  virtual_network_name = azurerm_virtual_network.stamp.name
  address_prefixes     = [each.value]
}
resource "azurerm_private_dns_zone" "sites" {
  name                = "privatelink.azurewebsites.net"
  resource_group_name = azurerm_resource_group.stamp.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "stamp" {
  name                = "link-${var.name}"
  private_dns_zone_id = azurerm_private_dns_zone.sites.id
  virtual_network_id  = azurerm_virtual_network.stamp.id
  tags                = local.tags
}
resource "azurerm_private_endpoint" "stamp" {
  name                = "pe-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  subnet_id           = azurerm_subnet.stamp["origins"].id
  private_service_connection {
    name                           = "site"
    private_connection_resource_id = azurerm_linux_web_app.stamp.id
    subresource_names              = ["sites"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "sites"
    private_dns_zone_ids = [azurerm_private_dns_zone.sites.id]
  }
  tags = local.tags
}
resource "azurerm_public_ip" "gateway" {
  name                = "pip-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  domain_name_label   = var.name
  tags                = local.tags
}
resource "azurerm_web_application_firewall_policy" "regional" {
  name                = "waf-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  tags                = local.tags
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
  custom_rules {
    name      = "BlockAcceptancePath"
    priority  = 100
    rule_type = "MatchRule"
    action    = "Block"
    match_conditions {
      match_variables { variable_name = "RequestUri" }
      operator     = "EndsWith"
      match_values = ["/waf-check"]
    }
  }
}
resource "azurerm_application_gateway" "regional" {
  name                = "gw-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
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
    subnet_id = azurerm_subnet.stamp["gateway"].id
  }
  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.gateway.id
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
    fqdns = [azurerm_linux_web_app.stamp.default_hostname]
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
  request_routing_rule {
    name                       = "app"
    rule_type                  = "Basic"
    http_listener_name         = "https"
    backend_address_pool_name  = "app"
    backend_http_settings_name = "app"
    priority                   = 100
  }
  depends_on = [azurerm_private_endpoint.stamp, azurerm_private_dns_zone_virtual_network_link.stamp]
}
resource "azurerm_log_analytics_workspace" "stamp" {
  name                = "log-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "gateway" {
  name                       = "gateway"
  target_resource_id         = azurerm_application_gateway.regional.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.stamp.id
  enabled_log { category = "ApplicationGatewayAccessLog" }
  enabled_log { category = "ApplicationGatewayFirewallLog" }
}
output "origin" {
  value = {
    region               = var.location
    site_id              = azurerm_linux_web_app.stamp.id
    hostname             = azurerm_linux_web_app.stamp.default_hostname
    gateway_public_ip_id = azurerm_public_ip.gateway.id
  }
}
