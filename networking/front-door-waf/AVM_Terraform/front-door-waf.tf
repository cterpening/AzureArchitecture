# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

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

module "frontdoor_main" {
  source  = "Azure/avm-res-cdn-profile/azurerm"
  version = "0.3.0"

  name                = "afd-${var.project_name}-${local.resource_suffix}"
  tags                = local.common_tags
  resource_group_name = azurerm_resource_group.main.name
  location            = "Global"
  sku                 = "Premium_AzureFrontDoor"
  enable_telemetry    = false
}

resource "azurerm_cdn_frontdoor_endpoint" "main" {
  name                     = "fde-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_profile_id = module.frontdoor_main.resource_id
  tags                     = local.common_tags
}

resource "azurerm_cdn_frontdoor_origin_group" "main" {
  name                     = "og-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_profile_id = module.frontdoor_main.resource_id

  load_balancing {
    sample_size                 = 4
    successful_samples_required = 3
  }

  health_probe {
    path                = "/health"
    request_type        = "HEAD"
    protocol            = "Https"
    interval_in_seconds = 30
  }
}

resource "azurerm_cdn_frontdoor_origin" "primary" {
  name                          = "origin-primary-${local.resource_suffix}"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.main.id
  enabled                       = true

  host_name          = azurerm_linux_web_app.main.default_hostname
  origin_host_header = azurerm_linux_web_app.main.default_hostname
  priority           = 1
  weight             = 1000

  certificate_name_check_enabled = true
  https_port                     = 443
  http_port                      = 80
}

resource "azurerm_cdn_frontdoor_route" "main" {
  name                          = "route-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.main.id

  cdn_frontdoor_origin_ids = [azurerm_cdn_frontdoor_origin.primary.id]

  https_redirect_enabled = true
  patterns_to_match      = ["/*"]
  supported_protocols    = ["Http", "Https"]
  forwarding_protocol    = "HttpsOnly"
  link_to_default_domain = true
}

resource "azurerm_cdn_frontdoor_firewall_policy" "main" {
  name                              = "waf${var.project_name}${local.resource_suffix}"
  resource_group_name               = azurerm_resource_group.main.name
  sku_name                          = module.frontdoor_main.resource.body.sku.name
  enabled                           = true
  mode                              = "Prevention"
  redirect_url                      = "https://www.microsoft.com"
  custom_block_response_status_code = 403
  tags                              = local.common_tags

  managed_rule {
    type    = "DefaultRuleSet"
    version = "1.0"
    action  = "Block"
  }

  managed_rule {
    type    = "Microsoft_BotManagerRuleSet"
    version = "1.0"
    action  = "Block"
  }

  custom_rule {
    name                           = "BlockSuspiciousUserAgent"
    enabled                        = true
    priority                       = 100
    rate_limit_duration_in_minutes = 1
    rate_limit_threshold           = 100
    type                           = "RateLimitRule"
    action                         = "Block"

    match_condition {
      match_variable     = "RequestUri"
      operator           = "Contains"
      negation_condition = false
      match_values       = ["/api/"]
    }
  }
}

resource "azurerm_cdn_frontdoor_security_policy" "main" {
  name                     = "sec-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_profile_id = module.frontdoor_main.resource_id

  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.main.id
      association {
        domain {
          cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.main.id
        }
        patterns_to_match = ["/*"]
      }
    }
  }
}

resource "azurerm_service_plan" "main" {
  name                = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  tags                = local.common_tags
}

resource "azurerm_linux_web_app" "main" {
  name                = "app-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.main.id
  tags                = local.common_tags

  site_config {
    always_on = true
    application_stack {
      node_version = "24-lts"
    }
  }

  app_settings = {
    APPLICATIONINSIGHTS_CONNECTION_STRING = one(azurerm_application_insights.main[*].connection_string)
  }

  identity {
    type = "SystemAssigned"
  }
}
