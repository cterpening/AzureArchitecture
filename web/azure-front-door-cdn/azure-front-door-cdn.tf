# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_cdn_frontdoor_profile" "main" {
  name                = "afd-cdn-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "Standard_AzureFrontDoor"
  tags                = local.tags
}

resource "azurerm_cdn_frontdoor_endpoint" "main" {
  name                     = local.endpoint_name
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  tags                     = local.tags
}

resource "azurerm_cdn_frontdoor_origin_group" "main" {
  name                     = "og-main"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id

  load_balancing {
    sample_size                 = 4
    successful_samples_required = 3
  }
}

resource "azurerm_cdn_frontdoor_origin" "main" {
  name                           = "origin-main"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.main.id
  host_name                      = local.origin_host_name
  origin_host_header             = local.origin_host_name
  http_port                      = 80
  https_port                     = 443
  certificate_name_check_enabled = true
  enabled                        = true

  lifecycle {
    precondition {
      condition     = var.origin_kind != "existing" || var.existing_origin_host_name != null
      error_message = "Supply existing_origin_host_name for an existing origin."
    }
  }
}

resource "azurerm_cdn_frontdoor_route" "main" {
  name                          = "route-main"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.main.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.main.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.main.id]
  patterns_to_match             = var.origin_kind == "static-web-app-media" ? ["/media/*"] : ["/*"]
  supported_protocols           = ["Http", "Https"]
  https_redirect_enabled        = true
  forwarding_protocol           = "HttpsOnly"
  link_to_default_domain        = true

  dynamic "cache" {
    for_each = var.origin_kind == "existing" ? [] : [1]
    content {
      query_string_caching_behavior = var.origin_kind == "static-web-app-media" ? "IgnoreQueryString" : "UseQueryString"
    }
  }
}
