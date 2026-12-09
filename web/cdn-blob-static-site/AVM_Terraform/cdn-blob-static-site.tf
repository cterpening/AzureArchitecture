# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "static" {
  name                     = substr(local.storage_name, 0, 24)
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = local.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  static_website {
    index_document     = "index.html"
    error_404_document = "404.html"
  }

  tags = local.tags
}

# Classic CDN profiles are closed to new onboarding. Preserve the deployed origin timeout.
data "azurerm_client_config" "current" {}

data "azapi_resource" "existing_profile" {
  type                   = "Microsoft.Cdn/profiles@2023-07-01-preview"
  name                   = "cdnp-${local.prefix}"
  parent_id              = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${local.resource_group_name}"
  response_export_values = ["properties.originResponseTimeoutSeconds"]
}

module "cdn_cdn" {
  response_timeout_seconds = coalesce(try(data.azapi_resource.existing_profile.output.properties.originResponseTimeoutSeconds, null), 60)
  source                   = "Azure/avm-res-cdn-profile/azurerm"
  version                  = "0.3.0"

  name                = "cdnp-${local.prefix}"
  location            = "global"
  tags                = local.tags
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard_Microsoft"
  enable_telemetry    = false
}

resource "azurerm_cdn_endpoint" "endpoint" {
  name                = "cdne-${local.prefix}"
  profile_name        = module.cdn_cdn.resource_name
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
