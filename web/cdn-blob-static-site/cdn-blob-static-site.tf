# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "static" {
  name                            = substr(local.storage_name, 0, 24)
  resource_group_name             = azurerm_resource_group.rg.name
  location                        = local.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  account_kind                    = "StorageV2"

  tags = local.tags
}

resource "azurerm_storage_account_static_website" "static" {
  storage_account_id = azurerm_storage_account.static.id
  index_document     = "index.html"
  error_404_document = "404.html"
}

resource "azurerm_cdn_profile" "cdn" {
  name                = "cdnp-${local.prefix}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = "global"
  sku                 = "Standard_Microsoft"
  tags                = local.tags
}

resource "azurerm_cdn_endpoint" "endpoint" {
  name                = "cdne-${local.prefix}"
  profile_name        = azurerm_cdn_profile.cdn.name
  resource_group_name = azurerm_resource_group.rg.name
  location            = "global"

  origin {
    name      = "blob-static-origin"
    host_name = azurerm_storage_account.static.primary_web_host
  }

  origin_host_header = azurerm_storage_account.static.primary_web_host

  is_http_allowed  = false
  is_https_allowed = true

  delivery_rule {
    name  = "EnforceHTTPS"
    order = 1

    request_scheme_condition {
      operator     = "Equal"
      match_values = ["HTTP"]
    }

    url_redirect_action {
      redirect_type = "Found"
      protocol      = "Https"
    }
  }

  tags = local.tags
}