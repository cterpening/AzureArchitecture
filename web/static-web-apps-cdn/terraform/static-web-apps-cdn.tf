# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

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

resource "azurerm_storage_account" "assets" {
  name                            = "st${var.project_name}${local.resource_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS"
  allow_nested_items_to_be_public = true
  min_tls_version                 = "TLS1_2"
  tags                            = local.common_tags

  blob_properties {
    cors_rule {
      allowed_headers    = ["*"]
      allowed_methods    = ["GET", "HEAD", "OPTIONS"]
      allowed_origins    = ["*"]
      exposed_headers    = ["ETag"]
      max_age_in_seconds = 3600
    }

    delete_retention_policy {
      days = 7
    }
  }
}

resource "azurerm_storage_account_static_website" "assets" {
  storage_account_id = azurerm_storage_account.assets.id
  index_document     = "index.html"
  error_404_document = "404.html"
}

resource "azurerm_storage_container" "media" {
  name                  = "media"
  storage_account_id    = azurerm_storage_account.assets.id
  container_access_type = "blob"
}

resource "azurerm_static_web_app" "main" {
  name                = "swa-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.static_web_app_location
  sku_tier            = var.swa_sku_tier
  sku_size            = var.swa_sku_size
  tags                = local.common_tags
}

resource "azurerm_cdn_profile" "main" {
  name                = "cdn-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = "global"
  sku                 = var.cdn_sku
  tags                = local.common_tags
}

resource "azurerm_cdn_endpoint" "assets" {
  name                = "cdn-assets-${var.project_name}-${local.resource_suffix}"
  profile_name        = azurerm_cdn_profile.main.name
  resource_group_name = azurerm_resource_group.main.name
  location            = "global"
  tags                = local.common_tags

  origin {
    name      = "blob-origin"
    host_name = azurerm_storage_account.assets.primary_blob_host
  }

  origin_host_header = azurerm_storage_account.assets.primary_blob_host

  is_http_allowed  = false
  is_https_allowed = true

  querystring_caching_behaviour = "IgnoreQueryString"

  delivery_rule {
    name  = "EnforceHTTPS"
    order = 1

    request_scheme_condition {
      operator     = "Equal"
      match_values = ["HTTP"]
    }

    url_redirect_action {
      redirect_type = "PermanentRedirect"
      protocol      = "Https"
    }
  }
}
