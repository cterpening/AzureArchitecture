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
variable "origin_hostname" {
  type = string
  validation {
    condition     = var.origin_hostname != var.listener_host && can(regex("^[a-z0-9-]+([.][a-z0-9-]+)+$", var.origin_hostname))
    error_message = "Use a separate origin hostname covered by the Gateway listener certificate."
  }
}
variable "private_link_region" { type = string }
variable "private_link_service_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[a-f0-9-]{36}/resourceGroups/[^/]+/providers/Microsoft[.]Network/privateLinkServices/[^/]+$", var.private_link_service_id))
    error_message = "Supply the full ID of the AKS load balancer's Private Link Service."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  name = "aks-${var.name_suffix}"
  tags = merge({
    Environment        = "dev"
    Workload           = "aks-front-door"
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "unassigned"
    DataClassification = "Internal"
  }, var.tags)
}
resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name}"
  location = var.private_link_region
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
  name                           = "aks"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.regional.id
  host_name                      = var.origin_hostname
  origin_host_header             = var.origin_hostname
  enabled                        = true
  priority                       = 1
  weight                         = 1000
  certificate_name_check_enabled = true
  private_link {
    location               = var.private_link_region
    private_link_target_id = var.private_link_service_id
    request_message        = "Private Front Door ${local.name} AKS origin"
  }
}

resource "azurerm_cdn_frontdoor_route" "main" {
  name                            = "all-paths"
  cdn_frontdoor_endpoint_id       = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id   = azurerm_cdn_frontdoor_origin_group.regional.id
  cdn_frontdoor_origin_ids        = [azurerm_cdn_frontdoor_origin.regional.id]
  enabled                         = true
  supported_protocols             = ["Http", "Https"]
  patterns_to_match               = ["/*"]
  forwarding_protocol             = "HttpsOnly"
  https_redirect_enabled          = true
  link_to_default_domain          = false
  cdn_frontdoor_custom_domain_ids = [azurerm_cdn_frontdoor_custom_domain.app.id]
}

resource "azurerm_cdn_frontdoor_firewall_policy" "main" {
  name                = "wafaks${var.name_suffix}"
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



output "edge_endpoint" { value = azurerm_cdn_frontdoor_endpoint.main.host_name }
output "front_door_id" { value = azurerm_cdn_frontdoor_profile.main.resource_guid }
output "domain_validation_token" { value = azurerm_cdn_frontdoor_custom_domain.app.validation_token }
