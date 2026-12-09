resource "azurerm_cdn_frontdoor_profile" "main" {
  count = var.enable_front_door ? 1 : 0

  name                = local.front_door_name
  resource_group_name = azurerm_resource_group.main.name
  sku_name            = "Standard_AzureFrontDoor"

  tags = local.tags
}

resource "azurerm_cdn_frontdoor_endpoint" "game_assets" {
  count = var.enable_front_door ? 1 : 0

  name                     = "ep-assets-${local.name_prefix}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main[0].id

  tags = local.tags
}

resource "azurerm_cdn_frontdoor_origin_group" "game_assets" {
  count = var.enable_front_door ? 1 : 0

  name                     = "og-game-assets"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main[0].id

  load_balancing {
    sample_size                        = 4
    successful_samples_required        = 3
    additional_latency_in_milliseconds = 50
  }

  health_probe {
    path                = "/health"
    request_type        = "HEAD"
    protocol            = "Https"
    interval_in_seconds = 30
  }

  session_affinity_enabled = false
}

resource "azurerm_cdn_frontdoor_origin" "storage" {
  count = var.enable_front_door ? 1 : 0

  name                          = "origin-storage"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.game_assets[0].id
  enabled                       = true

  certificate_name_check_enabled = true
  host_name                      = azurerm_storage_account.assets.primary_blob_host
  origin_host_header             = azurerm_storage_account.assets.primary_blob_host
  priority                       = 1
  weight                         = 1000
  http_port                      = 80
  https_port                     = 443
}

resource "azurerm_cdn_frontdoor_route" "game_assets" {
  count = var.enable_front_door ? 1 : 0

  name                          = "route-game-assets"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.game_assets[0].id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.game_assets[0].id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.storage[0].id]
  enabled                       = true

  forwarding_protocol    = "HttpsOnly"
  https_redirect_enabled = true
  patterns_to_match      = ["/*"]
  supported_protocols    = ["Http", "Https"]

  cache {
    query_string_caching_behavior = "IgnoreQueryString"
    compression_enabled           = true
    content_types_to_compress = [
      "application/eot",
      "application/font",
      "application/json",
      "application/opentype",
      "application/otf",
      "application/pkcs7-mime",
      "application/truetype",
      "application/ttf",
      "application/vnd.ms-fontobject",
      "application/xhtml+xml",
      "application/xml",
      "application/xml+rss",
      "image/svg+xml",
      "text/css",
      "text/html",
      "text/javascript",
      "text/plain",
    ]
  }

  depends_on = [azurerm_cdn_frontdoor_origin.storage]
}
