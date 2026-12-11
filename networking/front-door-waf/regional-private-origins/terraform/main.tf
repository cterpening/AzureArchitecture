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

variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  name    = "ingress-${var.name_suffix}"
  stamps  = { for i, name in ["primary", "secondary"] : name => { region = var.regions[i], priority = i + 1 } }
  startup = "printf '%s' '${filebase64("${path.module}/../origin.cjs")}' | base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs"
  tags = merge({
    Environment        = "dev"
    Workload           = "regional-private-ingress"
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
  public_network_access_enabled = false
  tags                          = local.tags
  identity { type = "SystemAssigned" }
  site_config {
    always_on        = true
    app_command_line = local.startup
    application_stack { node_version = "24-lts" }
  }
  app_settings = { ORIGIN_ROLE = each.key, DEPLOYMENT_REGION = each.value.region, ORIGIN_READY = "true" }
}

resource "azurerm_cdn_frontdoor_profile" "main" {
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
  priority                       = each.value.priority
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
  name                          = "all-paths"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.regional.id
  cdn_frontdoor_origin_ids      = [for origin in azurerm_cdn_frontdoor_origin.regional : origin.id]
  enabled                       = true
  supported_protocols           = ["Http", "Https"]
  patterns_to_match             = ["/*"]
  forwarding_protocol           = "HttpsOnly"
  https_redirect_enabled        = true
  link_to_default_domain        = true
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

output "endpoint_hostname" { value = azurerm_cdn_frontdoor_endpoint.main.host_name }
output "web_apps" { value = { for role, app in azurerm_linux_web_app.regional : role => app.name } }
