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
  description = "Globally unique suffix for App Service and Front Door DNS names."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{3,15}$", var.name_suffix))
    error_message = "Use 3–15 lowercase letters or digits."
  }
}

variable "regions" {
  description = "Primary and secondary Azure region identifiers supporting Front Door Private Link."
  type        = list(string)
  default     = ["eastus2", "westus2"]
  validation {
    condition     = length(var.regions) == 2 && length(toset(var.regions)) == 2 && alltrue([for r in var.regions : can(regex("^[a-z0-9]+$", r))])
    error_message = "Supply two distinct lowercase Azure region identifiers."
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

variable "release" {
  type    = string
  default = "v1"
  validation {
    condition     = contains(["v1", "v2"], var.release)
    error_message = "Select release v1 or v2."
  }
}
variable "alternative_host" {
  type        = string
  default     = ""
  description = "CloudFront distribution hostname, populated after deploying the alternate CDN."
  validation {
    condition     = var.alternative_host == "" || can(regex("^[a-z0-9]+[.]cloudfront[.]net$", var.alternative_host))
    error_message = "Use the distribution hostname returned by the CloudFormation stack."
  }
}
variable "traffic_mode" {
  type    = string
  default = "edge"
  validation {
    condition     = contains(["edge", "canary", "cloudfront"], var.traffic_mode) && (var.traffic_mode == "edge" || var.alternative_host != "")
    error_message = "Select edge, or provide the alternative distribution to select canary or cloudfront."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  name    = "assets-${var.name_suffix}"
  stamps  = { for i, name in ["primary", "secondary"] : name => { region = var.regions[i], priority = i + 1 } }
  startup = "printf '%s' '${filebase64("${path.module}/../origin.cjs")}' | base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs"
  tags = merge({
    Environment        = "dev"
    Workload           = "multi-cdn-content"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name}"
  location = var.regions[0]
  tags     = local.tags
}

resource "azurerm_service_plan" "regional" {
  for_each            = local.stamps
  name                = "asp-${local.name}-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  location            = each.value.region
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = local.tags
}

resource "azurerm_linux_web_app" "regional" {
  for_each                      = local.stamps
  name                          = "app-${local.name}-${each.key}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = each.value.region
  service_plan_id               = azurerm_service_plan.regional[each.key].id
  https_only                    = true
  public_network_access_enabled = true
  client_affinity_enabled       = false
  tags                          = local.tags
  identity { type = "SystemAssigned" }
  site_config {
    always_on        = true
    app_command_line = local.startup
    application_stack { node_version = "24-lts" }
  }
  app_settings = { RELEASE = var.release, DEPLOYMENT_REGION = each.value.region, ORIGIN_READY = "true" }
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
  for_each                       = local.stamps
  name                           = each.key
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.regional.id
  host_name                      = azurerm_linux_web_app.regional[each.key].default_hostname
  origin_host_header             = azurerm_linux_web_app.regional[each.key].default_hostname
  enabled                        = true
  priority                       = each.key == "primary" ? 1 : 2
  weight                         = 1000
  certificate_name_check_enabled = true
  private_link {
    location               = each.value.region
    private_link_target_id = azurerm_linux_web_app.regional[each.key].id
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

resource "azurerm_cdn_frontdoor_route" "assets" {
  name                          = "assets"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.regional.id
  cdn_frontdoor_origin_ids      = [for origin in azurerm_cdn_frontdoor_origin.regional : origin.id]
  cache { query_string_caching_behavior = "IgnoreQueryString" }
  enabled                         = true
  supported_protocols             = ["Http", "Https"]
  patterns_to_match               = ["/assets/*"]
  forwarding_protocol             = "HttpsOnly"
  https_redirect_enabled          = true
  link_to_default_domain          = true
  cdn_frontdoor_custom_domain_ids = [azurerm_cdn_frontdoor_custom_domain.app.id]
}

resource "azurerm_cdn_frontdoor_firewall_policy" "main" {
  name                = "wafassets${var.name_suffix}"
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



resource "azurerm_traffic_manager_profile" "content" {
  name                   = "cdn-${local.name}"
  resource_group_name    = azurerm_resource_group.main.name
  traffic_routing_method = "Weighted"
  tags                   = local.tags
  dns_config {
    relative_name = "cdn-${local.name}"
    ttl           = 30
  }
  monitor_config {
    protocol = "HTTPS"
    port     = 443
    path     = "/health"
  }
}
resource "azurerm_traffic_manager_external_endpoint" "front_door" {
  name                 = "front-door"
  profile_id           = azurerm_traffic_manager_profile.content.id
  target               = azurerm_cdn_frontdoor_endpoint.main.host_name
  always_serve_enabled = true
  enabled              = var.traffic_mode != "cloudfront"
  weight               = 99
}
resource "azurerm_traffic_manager_external_endpoint" "cloudfront" {
  count                = var.alternative_host == "" ? 0 : 1
  name                 = "cloudfront"
  profile_id           = azurerm_traffic_manager_profile.content.id
  target               = var.alternative_host
  always_serve_enabled = true
  enabled              = var.traffic_mode != "edge"
  weight               = 1
}
resource "azurerm_monitor_diagnostic_setting" "health" {
  name                       = "traffic-health"
  target_resource_id         = azurerm_traffic_manager_profile.content.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category_group = "allLogs" }
}
output "origins" { value = { for k, app in azurerm_linux_web_app.regional : k => app.default_hostname } }
output "edge_hostname" { value = azurerm_cdn_frontdoor_endpoint.main.host_name }
output "client_cname" { value = azurerm_traffic_manager_profile.content.fqdn }
output "domain_validation_token" { value = azurerm_cdn_frontdoor_custom_domain.app.validation_token }
