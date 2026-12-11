mock_provider "azurerm" {}

variables { name_suffix = "test0123" }

run "two_private_regional_origins" {
  command = plan
  assert {
    condition = (
      toset([for app in azurerm_linux_web_app.regional : app.location]) == toset(["eastus2", "westus2"]) &&
      alltrue([for key, app in azurerm_linux_web_app.regional :
        !app.public_network_access_enabled && app.https_only && app.app_settings["ORIGIN_ROLE"] == key &&
        one(app.site_config).app_command_line == local.startup
      ]) &&
      alltrue([for key, origin in azurerm_cdn_frontdoor_origin.regional :
        origin.enabled && origin.certificate_name_check_enabled && one(origin.private_link).target_type == "sites" &&
        one(origin.private_link).location == azurerm_linux_web_app.regional[key].location
      ]) &&
      azurerm_cdn_frontdoor_origin.regional["primary"].priority == 1 &&
      azurerm_cdn_frontdoor_origin.regional["secondary"].priority == 2
    )
    error_message = "Two distinct private Linux web apps must serve the payload through prioritized Private Link origins."
  }
  assert {
    condition = (
      azurerm_cdn_frontdoor_profile.main.sku_name == "Premium_AzureFrontDoor" &&
      one(azurerm_cdn_frontdoor_origin_group.regional.health_probe).path == "/health" &&
      one(azurerm_cdn_frontdoor_origin_group.regional.health_probe).request_type == "HEAD" &&
      one(azurerm_cdn_frontdoor_origin_group.regional.health_probe).protocol == "Https" &&
      one(azurerm_cdn_frontdoor_origin_group.regional.load_balancing).sample_size == 4 &&
      one(azurerm_cdn_frontdoor_origin_group.regional.load_balancing).successful_samples_required == 3 &&
      azurerm_cdn_frontdoor_route.main.forwarding_protocol == "HttpsOnly" &&
      length(azurerm_cdn_frontdoor_route.main.cache) == 0 &&
      azurerm_cdn_frontdoor_firewall_policy.main.mode == "Prevention" &&
      one(azurerm_cdn_frontdoor_firewall_policy.main.managed_rule).type == "Microsoft_DefaultRuleSet" &&
      one(azurerm_cdn_frontdoor_firewall_policy.main.custom_rule).action == "Block" &&
      toset([for item in azurerm_monitor_diagnostic_setting.edge.enabled_log : item.category]) == toset([
        "FrontDoorAccessLog", "FrontDoorHealthProbeLog", "FrontDoorWebApplicationFirewallLog"
      ])
    )
    error_message = "The edge must probe both origins, send uncached HTTPS and record WAF, probe and access decisions."
  }
}

run "reject_single_region" {
  command = plan
  variables { regions = ["eastus2", "eastus2"] }
  expect_failures = [var.regions]
}
