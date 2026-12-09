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
  name                     = "ep-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_profile_id = module.frontdoor_main.resource_id
  tags                     = local.common_tags
}

resource "azurerm_cdn_frontdoor_origin_group" "main" {
  name                     = "og-primary"
  cdn_frontdoor_profile_id = module.frontdoor_main.resource_id
  session_affinity_enabled = false

  health_probe {
    interval_in_seconds = 30
    protocol            = "Https"
    request_type        = "HEAD"
  }

  load_balancing {
    sample_size                 = 4
    successful_samples_required = 3
  }
}

resource "azurerm_cdn_frontdoor_origin" "main" {
  name                           = "app-origin"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.main.id
  enabled                        = true
  host_name                      = var.origin_host_name
  http_port                      = 80
  https_port                     = 443
  priority                       = 1
  weight                         = 1000
  certificate_name_check_enabled = true
}

resource "azurerm_cdn_frontdoor_route" "main" {
  name                          = "default-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.main.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.main.id]
  patterns_to_match             = ["/*"]
  supported_protocols           = ["Http", "Https"]
  https_redirect_enabled        = true
  forwarding_protocol           = "HttpsOnly"
  link_to_default_domain        = true
}
