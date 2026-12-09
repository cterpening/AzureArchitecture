locals {
  create_storage = var.origin_kind != "existing" && var.existing_origin_host_name == null
  create_web_app = local.create_storage && var.origin_kind == "static-web-app-media"
  name_suffix    = substr(md5(lower(azurerm_resource_group.main.id)), 0, 15)
  endpoint_name  = coalesce(var.endpoint_name, var.origin_kind == "existing" ? "ep-${var.environment}" : "ep-${local.name_suffix}")

  storage_origin = !local.create_storage ? null : (
    var.origin_kind == "blob-website" ? azurerm_storage_account.origin[0].primary_web_host : azurerm_storage_account.origin[0].primary_blob_host
  )
  origin_host_name = var.existing_origin_host_name != null ? var.existing_origin_host_name : local.storage_origin
}

resource "azurerm_storage_account" "origin" {
  count                           = local.create_storage ? 1 : 0
  name                            = "stafd${local.name_suffix}"
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = var.origin_kind == "static-web-app-media" ? "GRS" : "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = var.origin_kind == "static-web-app-media"
  tags                            = local.tags

  dynamic "blob_properties" {
    for_each = var.origin_kind == "static-web-app-media" ? [1] : []
    content {
      delete_retention_policy {
        days = 7
      }

      cors_rule {
        allowed_headers    = ["*"]
        allowed_methods    = ["GET", "HEAD", "OPTIONS"]
        allowed_origins    = ["*"]
        exposed_headers    = ["ETag"]
        max_age_in_seconds = 3600
      }
    }
  }
}

resource "azurerm_storage_account_static_website" "origin" {
  count              = local.create_storage && var.origin_kind == "blob-website" ? 1 : 0
  storage_account_id = azurerm_storage_account.origin[0].id
  index_document     = "index.html"
  error_404_document = "404.html"
}

resource "azurerm_storage_container" "media" {
  count                 = local.create_web_app ? 1 : 0
  name                  = "media"
  storage_account_id    = azurerm_storage_account.origin[0].id
  container_access_type = "blob"
}

resource "azurerm_static_web_app" "site" {
  count               = local.create_web_app ? 1 : 0
  name                = "swa-${local.name_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.static_web_app_location
  sku_tier            = var.static_web_app_sku
  sku_size            = var.static_web_app_sku
  tags                = local.tags
}
