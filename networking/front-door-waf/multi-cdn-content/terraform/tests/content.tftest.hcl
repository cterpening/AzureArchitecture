mock_provider "azurerm" {}
variables {
  name_suffix             = "test0123"
  listener_host           = "assets.example.com"
  certificate_identity_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/cert-reader"
  certificate_uri         = "https://certs.vault.azure.net/certificates/assets"
}
run "bootstrap_without_external_distribution" {
  command = plan
  assert {
    condition = (
      length(azurerm_traffic_manager_external_endpoint.cloudfront) == 0 && azurerm_traffic_manager_external_endpoint.front_door.enabled &&
      length(azurerm_linux_web_app.regional) == 2 && azurerm_cdn_frontdoor_origin.regional["primary"].priority == 1 &&
      azurerm_cdn_frontdoor_origin.regional["secondary"].priority == 2 &&
      alltrue([for k, app in azurerm_linux_web_app.regional : app.public_network_access_enabled && app.https_only && !app.client_affinity_enabled &&
      app.app_settings["RELEASE"] == "v1" && app.app_settings["DEPLOYMENT_REGION"] == local.stamps[k].region]) &&
      toset(azurerm_cdn_frontdoor_route.assets.patterns_to_match) == toset([join("/", ["", "assets", "*"])]) &&
      one(azurerm_cdn_frontdoor_route.assets.cache).query_string_caching_behavior == "IgnoreQueryString" &&
      azurerm_cdn_frontdoor_route.assets.forwarding_protocol == "HttpsOnly" &&
      toset(azurerm_cdn_frontdoor_route.main.patterns_to_match) == toset([join("/", ["", "*"])]) && length(azurerm_cdn_frontdoor_route.main.cache) == 0 &&
      azurerm_cdn_frontdoor_custom_domain.app.host_name == var.listener_host && azurerm_cdn_frontdoor_firewall_policy.main.mode == "Prevention"
    )
    error_message = "Two ready public asset origins must serve identical releases through the shared hostname with caching confined to immutable paths."
  }
}
run "prefill_one_percent" {
  command = plan
  variables {
    alternative_host = "dabcd123.cloudfront.net"
    traffic_mode     = "canary"
  }
  assert {
    condition = (
      azurerm_traffic_manager_external_endpoint.front_door.enabled && one(azurerm_traffic_manager_external_endpoint.cloudfront).enabled &&
      azurerm_traffic_manager_external_endpoint.front_door.weight == 99 && one(azurerm_traffic_manager_external_endpoint.cloudfront).weight == 1 &&
      one(azurerm_traffic_manager_external_endpoint.cloudfront).target == var.alternative_host
    )
    error_message = "Both actively selected CDN targets must participate in a 99:1 weighted DNS split."
  }
}
run "alternate_serves_new_release" {
  command = plan
  variables {
    alternative_host = "dabcd123.cloudfront.net"
    traffic_mode     = "cloudfront"
    release          = "v2"
  }
  assert {
    condition     = !azurerm_traffic_manager_external_endpoint.front_door.enabled && one(azurerm_traffic_manager_external_endpoint.cloudfront).enabled && alltrue([for app in azurerm_linux_web_app.regional : app.app_settings["RELEASE"] == "v2"])
    error_message = "The alternate must serve both updated origins following a cutover."
  }
}
run "reject_unprovisioned_alternate" {
  command = plan
  variables { traffic_mode = "cloudfront" }
  expect_failures = [var.traffic_mode]
}
run "reject_unknown_release" {
  command = plan
  variables { release = "latest" }
  expect_failures = [var.release]
}
