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
variable "publisher_email" { type = string }
variable "enable_ip_ddos_protection" {
  description = "Enable individually billed Azure DDoS IP Protection on the gateway public IP."
  type        = bool
  default     = false
}
variable "blocked_countries" {
  type    = set(string)
  default = []
  validation {
    condition     = alltrue([for code in var.blocked_countries : can(regex("^[A-Z]{2}$", code))])
    error_message = "Provide two-letter uppercase country codes for the optional geographic block."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  boundaries = jsondecode(file("${path.module}/../boundaries.json"))
  tags = merge({
    Environment        = "dev"
    Workload           = "protected-api"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
  startup = "printf '%s' '${filebase64("${path.module}/../backend.cjs")}' | base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs"
}
resource "azurerm_resource_group" "stamp" {
  name     = "rg-api-${var.name}"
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
  name                          = "api-origin-${var.name}"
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

  tags = local.tags
}


resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  address_space       = ["10.40.0.0/16"]
  tags                = local.tags
}
resource "azurerm_subnet" "main" {
  for_each                          = local.boundaries.subnets
  name                              = each.key
  resource_group_name               = azurerm_resource_group.stamp.name
  virtual_network_name              = azurerm_virtual_network.main.name
  address_prefixes                  = [each.value]
  private_endpoint_network_policies = each.key == "privateEndpoints" ? "NetworkSecurityGroupEnabled" : "Disabled"
}
resource "azurerm_network_security_group" "boundary" {
  for_each            = local.boundaries.allowedFrom
  name                = "nsg-${each.key}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  tags                = local.tags
  dynamic "security_rule" {
    for_each = each.value
    content {
      name                       = security_rule.key
      priority                   = security_rule.value.priority
      access                     = security_rule.value.access
      direction                  = "Inbound"
      protocol                   = "Tcp"
      source_address_prefix      = security_rule.value.source
      source_port_range          = "*"
      destination_address_prefix = "*"
      destination_port_range     = one(security_rule.value.ports)
    }
  }
}
resource "azurerm_subnet_network_security_group_association" "boundary" {
  for_each                  = local.boundaries.allowedFrom
  subnet_id                 = azurerm_subnet.main[each.key].id
  network_security_group_id = azurerm_network_security_group.boundary[each.key].id
}
resource "azurerm_api_management" "internal" {
  name                 = "apim-${var.name}"
  resource_group_name  = azurerm_resource_group.stamp.name
  location             = var.location
  publisher_name       = "API Platform"
  publisher_email      = var.publisher_email
  sku_name             = "Developer_1"
  virtual_network_type = "Internal"
  virtual_network_configuration { subnet_id = azurerm_subnet.main["apim"].id }
  identity { type = "SystemAssigned" }
  tags       = local.tags
  depends_on = [azurerm_subnet_network_security_group_association.boundary]
}
resource "azurerm_api_management_api" "scoped" {
  for_each              = toset(local.boundaries.services)
  name                  = each.key
  resource_group_name   = azurerm_resource_group.stamp.name
  api_management_name   = azurerm_api_management.internal.name
  display_name          = "${each.key} status"
  revision              = "1"
  path                  = each.key
  protocols             = ["https"]
  service_url           = "https://${azurerm_linux_web_app.stamp.default_hostname}"
  subscription_required = true
}
resource "azurerm_api_management_api_operation" "status" {
  for_each            = azurerm_api_management_api.scoped
  operation_id        = "status"
  api_name            = each.value.name
  api_management_name = azurerm_api_management.internal.name
  resource_group_name = azurerm_resource_group.stamp.name
  display_name        = "Read status"
  method              = "GET"
  url_template        = "/status"
}
resource "azurerm_api_management_api_policy" "enforce" {
  for_each            = azurerm_api_management_api.scoped
  api_name            = each.value.name
  api_management_name = azurerm_api_management.internal.name
  resource_group_name = azurerm_resource_group.stamp.name
  xml_content         = replace(file("${path.module}/../api-policy.xml"), "SCOPE", each.key)
}
resource "azurerm_api_management_subscription" "scoped" {
  for_each            = azurerm_api_management_api.scoped
  api_management_name = azurerm_api_management.internal.name
  resource_group_name = azurerm_resource_group.stamp.name
  api_id              = each.value.id
  display_name        = "${each.key} client"
  subscription_id     = "${each.key}-client"
  allow_tracing       = false
  state               = "active"
}
resource "azurerm_private_dns_zone" "sites" {
  name                = "privatelink.azurewebsites.net"
  resource_group_name = azurerm_resource_group.stamp.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "stamp" {
  name                = "link-${var.name}"
  private_dns_zone_id = azurerm_private_dns_zone.sites.id
  virtual_network_id  = azurerm_virtual_network.main.id
  tags                = local.tags
}
resource "azurerm_private_endpoint" "stamp" {
  name                = "pe-${var.name}"
  resource_group_name = azurerm_resource_group.stamp.name
  location            = var.location
  subnet_id           = azurerm_subnet.main["privateEndpoints"].id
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

resource "azurerm_private_dns_zone" "apim" {
  name                = "${azurerm_api_management.internal.name}.azure-api.net"
  resource_group_name = azurerm_resource_group.stamp.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "apim" {
  name                = "link-${var.name}"
  private_dns_zone_id = azurerm_private_dns_zone.apim.id
  virtual_network_id  = azurerm_virtual_network.main.id
  tags                = local.tags
}
resource "azurerm_private_dns_a_record" "apim" {
  name                = "@"
  private_dns_zone_id = azurerm_private_dns_zone.apim.id
  ttl                 = 30
  records             = azurerm_api_management.internal.private_ip_addresses
  tags                = local.tags
}
resource "azurerm_public_ip" "gateway" {
  name                 = "pip-${var.name}"
  resource_group_name  = azurerm_resource_group.stamp.name
  location             = var.location
  allocation_method    = "Static"
  sku                  = "Standard"
  domain_name_label    = var.name
  ddos_protection_mode = var.enable_ip_ddos_protection ? "Enabled" : "VirtualNetworkInherited"
  tags                 = local.tags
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
  dynamic "custom_rules" {
    for_each = length(var.blocked_countries) == 0 ? [] : [var.blocked_countries]
    content {
      name      = "BlockedCountries"
      priority  = 10
      rule_type = "MatchRule"
      action    = "Block"
      match_conditions {
        match_variables { variable_name = "RemoteAddr" }
        operator     = "GeoMatch"
        match_values = sort(tolist(custom_rules.value))
      }
    }
  }
  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }
    managed_rule_set {
      type    = "Microsoft_BotManagerRuleSet"
      version = "1.1"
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
    subnet_id = azurerm_subnet.main["gateway"].id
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
    fqdns = [azurerm_private_dns_zone.apim.name]
  }
  backend_address_pool { name = "sink" }
  probe {
    name                                      = "readiness"
    protocol                                  = "Https"
    pick_host_name_from_backend_http_settings = true
    path                                      = local.boundaries.probe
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
      paths                      = [local.boundaries.edgePath]
      backend_address_pool_name  = "app"
      backend_http_settings_name = "app"
    }
  }
  request_routing_rule {
    name               = "public"
    rule_type          = "PathBasedRouting"
    http_listener_name = "https"
    url_path_map_name  = "public-paths"
    priority           = 100
  }
  depends_on = [azurerm_private_dns_a_record.apim, azurerm_private_dns_zone_virtual_network_link.apim, azurerm_subnet_network_security_group_association.boundary]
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

resource "azurerm_monitor_diagnostic_setting" "apis" {
  name                       = "gateway-decisions"
  target_resource_id         = azurerm_api_management.internal.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.stamp.id
  enabled_log { category = "GatewayLogs" }
}
output "public_ip" { value = azurerm_public_ip.gateway.ip_address }
output "internal_hostname" { value = azurerm_private_dns_zone.apim.name }
output "client_subnet_id" { value = azurerm_subnet.main["clients"].id }
output "subscription_ids" { value = { for k, s in azurerm_api_management_subscription.scoped : k => s.id } }
