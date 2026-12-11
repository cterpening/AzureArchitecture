terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "name_suffix" {
  type = string
  validation {
    condition     = can(regex("^[a-z0-9]{3,15}$", var.name_suffix))
    error_message = "Use 3–15 lowercase letters or digits."
  }
}
variable "listener_host" { type = string }
variable "certificate_identity_id" { type = string }
variable "certificate_uri" {
  type        = string
  description = "Versionless HTTPS certificate URI to the customer certificate in Key Vault."
  validation {
    condition     = can(regex("^https://[a-z0-9-]+[.]vault[.]azure[.]net/certificates/[a-zA-Z0-9-]+/?$", var.certificate_uri))
    error_message = "Use a versionless Key Vault HTTPS certificate URI."
  }
}
variable "stamps" {
  type = map(object({ region = string, site_id = string, hostname = string, gateway_public_ip_id = string }))
  validation {
    condition = toset(keys(var.stamps)) == toset(["primary", "secondary"]) && alltrue([
      for values in [for field in ["region", "site_id", "hostname", "gateway_public_ip_id"] : [for s in var.stamps : lower(s[field])]] :
      length(distinct(values)) == 2
      ]) && alltrue([for s in var.stamps :
      can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft[.]Web/sites/[^/]+$", s.site_id)) &&
      can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft[.]Network/publicIPAddresses/[^/]+$", s.gateway_public_ip_id)) &&
      endswith(lower(s.hostname), ".azurewebsites.net")
    ])
    error_message = "Supply distinct primary and secondary regional site and public IP outputs."
  }
}
variable "traffic_mode" {
  type    = string
  default = "edge"
  validation {
    condition     = contains(["edge", "canary", "gateways"], var.traffic_mode)
    error_message = "Select edge, canary or gateways."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  name = "mch-${var.name_suffix}"
  tags = merge({
    Environment        = "dev"
    Workload           = "mission-critical-http"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name}"
  location = var.stamps["primary"].region
  tags     = local.tags
}
resource "azurerm_cdn_frontdoor_secret" "tls" {
  name                     = "customer-tls"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  secret {
    customer_certificate { key_vault_certificate_id = var.certificate_uri }
  }
}
resource "azurerm_cdn_frontdoor_custom_domain" "app" {
  name                     = "app"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  host_name                = var.listener_host
  tls {
    certificate_type        = "CustomerCertificate"
    cdn_frontdoor_secret_id = azurerm_cdn_frontdoor_secret.tls.id
    minimum_version         = "TLS12"
  }
}
resource "azurerm_cdn_frontdoor_profile" "main" {
  identity {
    type         = "UserAssigned"
    identity_ids = [var.certificate_identity_id]
  }
  name                = "afd-${local.name}"
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "Premium_AzureFrontDoor"
  tags                = local.tags
}

resource "azurerm_cdn_frontdoor_endpoint" "main" {
  name                     = "edge-${local.name}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  tags                     = local.tags
}

resource "azurerm_cdn_frontdoor_origin_group" "regional" {
  name                     = "regional"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  session_affinity_enabled = false
  load_balancing {
    sample_size                 = 4
    successful_samples_required = 3
  }
  health_probe {
    path                = "/health"
    protocol            = "Https"
    request_type        = "HEAD"
    interval_in_seconds = 30
  }
}

resource "azurerm_cdn_frontdoor_origin" "regional" {
  for_each                       = var.stamps
  name                           = each.key
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.regional.id
  host_name                      = each.value.hostname
  origin_host_header             = each.value.hostname
  enabled                        = true
  priority                       = each.key == "primary" ? 1 : 2
  weight                         = 1000
  certificate_name_check_enabled = true
  private_link {
    location               = each.value.region
    private_link_target_id = each.value.site_id
    target_type            = "sites"
    request_message        = "Private Front Door ${local.name} ${each.key} origin"
  }
}

resource "azurerm_cdn_frontdoor_route" "main" {
  name                            = "all-paths"
  cdn_frontdoor_endpoint_id       = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id   = azurerm_cdn_frontdoor_origin_group.regional.id
  cdn_frontdoor_origin_ids        = [for origin in azurerm_cdn_frontdoor_origin.regional : origin.id]
  enabled                         = true
  supported_protocols             = ["Http", "Https"]
  patterns_to_match               = ["/*"]
  forwarding_protocol             = "HttpsOnly"
  https_redirect_enabled          = true
  link_to_default_domain          = true
  cdn_frontdoor_custom_domain_ids = [azurerm_cdn_frontdoor_custom_domain.app.id]
}

resource "azurerm_cdn_frontdoor_firewall_policy" "main" {
  name                = "wafingress${var.name_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = azurerm_cdn_frontdoor_profile.main.sku_name
  mode                = "Prevention"
  enabled             = true
  tags                = local.tags
  managed_rule {
    type    = "Microsoft_DefaultRuleSet"
    version = "2.1"
    action  = "Block"
  }
  custom_rule {
    name     = "BlockAcceptancePath"
    priority = 100
    type     = "MatchRule"
    action   = "Block"
    match_condition {
      match_variable = "RequestUri"
      operator       = "EndsWith"
      match_values   = ["/waf-check"]
    }
  }
}

resource "azurerm_cdn_frontdoor_security_policy" "main" {
  name                     = "edge-waf"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.main.id
      association {
        domain { cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.main.id }
        domain { cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_custom_domain.app.id }
        patterns_to_match = ["/*"]
      }
    }
  }
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${local.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "edge" {
  name                       = "edge-decisions"
  target_resource_id         = azurerm_cdn_frontdoor_profile.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category = "FrontDoorAccessLog" }
  enabled_log { category = "FrontDoorHealthProbeLog" }
  enabled_log { category = "FrontDoorWebApplicationFirewallLog" }
}


resource "azurerm_traffic_manager_profile" "dns" {
  for_each               = { global = "Weighted", regional = "Performance" }
  name                   = "${local.name}-${each.key}"
  resource_group_name    = azurerm_resource_group.main.name
  traffic_routing_method = each.value
  tags                   = local.tags
  dns_config {
    relative_name = "${local.name}-${each.key}"
    ttl           = 30
  }
  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 9
    tolerated_number_of_failures = 3
    custom_header {
      name  = "Host"
      value = var.listener_host
    }
    expected_status_code_ranges = ["200-200"]
  }
}
resource "azurerm_traffic_manager_external_endpoint" "edge" {
  name                 = "front-door"
  profile_id           = azurerm_traffic_manager_profile.dns["global"].id
  target               = azurerm_cdn_frontdoor_endpoint.main.host_name
  weight               = 99
  enabled              = var.traffic_mode != "gateways"
  always_serve_enabled = true
}
resource "azurerm_traffic_manager_azure_endpoint" "gateway" {
  for_each           = var.stamps
  name               = each.key
  profile_id         = azurerm_traffic_manager_profile.dns["regional"].id
  target_resource_id = each.value.gateway_public_ip_id
}
resource "azurerm_traffic_manager_nested_endpoint" "gateways" {
  name                    = "regional-gateways"
  profile_id              = azurerm_traffic_manager_profile.dns["global"].id
  target_resource_id      = azurerm_traffic_manager_profile.dns["regional"].id
  minimum_child_endpoints = 1
  weight                  = 1
  enabled                 = var.traffic_mode != "edge"
  depends_on              = [azurerm_traffic_manager_azure_endpoint.gateway]
}
resource "azurerm_monitor_diagnostic_setting" "traffic" {
  for_each                   = azurerm_traffic_manager_profile.dns
  name                       = "traffic-health"
  target_resource_id         = each.value.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category_group = "allLogs" }
}
output "client_cname" { value = azurerm_traffic_manager_profile.dns["global"].fqdn }
output "edge_hostname" { value = azurerm_cdn_frontdoor_endpoint.main.host_name }
output "domain_validation_token" { value = azurerm_cdn_frontdoor_custom_domain.app.validation_token }
