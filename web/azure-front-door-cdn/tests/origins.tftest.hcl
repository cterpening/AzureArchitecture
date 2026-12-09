mock_provider "azurerm" {
  mock_resource "azurerm_storage_account" {
    override_during = plan
    defaults = {
      id                = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/mock/providers/Microsoft.Storage/storageAccounts/mockstore"
      primary_web_host  = "site.z13.web.core.windows.net"
      primary_blob_host = "assets.blob.core.windows.net"
    }
  }
}

run "new_storage_website" {
  command = plan
  variables {
    origin_kind        = "blob-website"
    log_retention_days = 60
  }

  assert {
    condition = (
      azurerm_cdn_frontdoor_profile.main.sku_name == "Standard_AzureFrontDoor" &&
      azurerm_storage_account_static_website.origin[0].index_document == "index.html" &&
      azurerm_storage_account_static_website.origin[0].error_404_document == "404.html" &&
      length(azurerm_static_web_app.site) == 0
    )
    error_message = "The site needs a Standard edge profile and the storage static website."
  }
  assert {
    condition = (
      azurerm_cdn_frontdoor_origin.main.host_name == "site.z13.web.core.windows.net" &&
      azurerm_cdn_frontdoor_origin.main.origin_host_header == azurerm_cdn_frontdoor_origin.main.host_name &&
      azurerm_cdn_frontdoor_origin.main.certificate_name_check_enabled
    )
    error_message = "The backend DNS name, Host header and TLS checks must use the website endpoint."
  }
  assert {
    condition = (
      contains(azurerm_cdn_frontdoor_route.main.patterns_to_match, format("%s*", "/")) &&
      azurerm_cdn_frontdoor_route.main.cache[0].query_string_caching_behavior == "UseQueryString" &&
      azurerm_cdn_frontdoor_route.main.https_redirect_enabled &&
      azurerm_cdn_frontdoor_route.main.forwarding_protocol == "HttpsOnly" &&
      azurerm_cdn_frontdoor_route.main.link_to_default_domain &&
      toset(azurerm_cdn_frontdoor_route.main.supported_protocols) == toset(["Http", "Https"])
    )
    error_message = "Front Door must redirect HTTP, forward HTTPS and cache by query on the website route."
  }
  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.main) == 1 &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 60
    )
    error_message = "The default profile monitoring must honor the requested retention."
  }
}

run "new_static_web_app_and_media" {
  command = plan
  variables {
    origin_kind        = "static-web-app-media"
    static_web_app_sku = "Free"
    enable_monitoring  = false
  }

  assert {
    condition = (
      azurerm_static_web_app.site[0].sku_tier == "Free" &&
      length(azurerm_storage_account_static_website.origin) == 0 &&
      azurerm_storage_container.media[0].name == "media" &&
      azurerm_storage_container.media[0].container_access_type == "blob" &&
      azurerm_storage_account.origin[0].account_replication_type == "GRS"
    )
    error_message = "An independent app and public media container must be present."
  }
  assert {
    condition = (
      azurerm_cdn_frontdoor_origin.main.host_name == "assets.blob.core.windows.net" &&
      azurerm_cdn_frontdoor_origin.main.origin_host_header == azurerm_cdn_frontdoor_origin.main.host_name &&
      toset(azurerm_cdn_frontdoor_route.main.patterns_to_match) == toset([format("%s*", "/media/")]) &&
      azurerm_cdn_frontdoor_route.main.cache[0].query_string_caching_behavior == "IgnoreQueryString"
    )
    error_message = "Only public media paths should reach the blob service."
  }
  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.main) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Disabling monitoring should skip the diagnostic setting and workspace."
  }
}

run "stage_existing_site" {
  command = plan
  variables {
    origin_kind               = "blob-website"
    existing_origin_host_name = "oldsite.z13.web.core.windows.net"
  }
  assert {
    condition = (
      length(azurerm_storage_account_static_website.origin) == 0 &&
      length(azurerm_storage_account.origin) == 0 &&
      output.origin_host_name == "oldsite.z13.web.core.windows.net" &&
      azurerm_cdn_frontdoor_origin.main.origin_host_header == output.origin_host_name
    )
    error_message = "Staging against a classic website must leave its storage in its original state."
  }
}

run "stage_existing_media" {
  command = plan
  variables {
    origin_kind               = "static-web-app-media"
    existing_origin_host_name = "oldassets.blob.core.windows.net"
  }
  assert {
    condition = (
      length(azurerm_static_web_app.site) == 0 &&
      length(azurerm_storage_container.media) == 0 &&
      length(azurerm_storage_account_static_website.origin) == 0 &&
      length(azurerm_storage_account.origin) == 0 &&
      azurerm_cdn_frontdoor_origin.main.origin_host_header == "oldassets.blob.core.windows.net" &&
      contains(azurerm_cdn_frontdoor_route.main.patterns_to_match, format("%s*", "/media/"))
    )
    error_message = "The parallel edge profile must reuse the existing assets origin and app."
  }
}

run "explicit_generic_origin" {
  command = plan
  variables {
    existing_origin_host_name = "origin.example.org"
  }
  assert {
    condition = (
      length(azurerm_storage_account_static_website.origin) == 0 &&
      length(azurerm_storage_account.origin) == 0 &&
      length(azurerm_cdn_frontdoor_route.main.cache) == 0 &&
      azurerm_cdn_frontdoor_endpoint.main.name == "ep-dev" &&
      azurerm_resource_group.main.name == "rg-azure-front-door-cdn-dev"
    )
    error_message = "Existing generic deployments retain their resource names and uncached route."
  }
}

run "require_generic_origin" {
  command         = plan
  expect_failures = [azurerm_cdn_frontdoor_origin.main]
}
