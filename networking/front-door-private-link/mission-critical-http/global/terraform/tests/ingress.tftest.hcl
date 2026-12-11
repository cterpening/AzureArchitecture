mock_provider "azurerm" {}
variables {
  name_suffix             = "test123"
  listener_host           = "app.example.com"
  certificate_identity_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/cert-reader"
  certificate_uri         = "https://mctest.vault.azure.net/certificates/listener"
  stamps = {
    primary = {
      region               = "eastus2"
      site_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/stamp-east/providers/Microsoft.Web/sites/app-mceast"
      hostname             = "app-mceast.azurewebsites.net"
      gateway_public_ip_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/stamp-east/providers/Microsoft.Network/publicIPAddresses/east"
    }
    secondary = {
      region               = "westus2"
      site_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/stamp-west/providers/Microsoft.Web/sites/app-mcwest"
      hostname             = "app-mcwest.azurewebsites.net"
      gateway_public_ip_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/stamp-west/providers/Microsoft.Network/publicIPAddresses/west"
    }
  }
}
run "default_front_door" {
  command = plan
  assert {
    condition = (
      azurerm_traffic_manager_external_endpoint.edge.enabled && azurerm_traffic_manager_external_endpoint.edge.always_serve_enabled &&
      !azurerm_traffic_manager_nested_endpoint.gateways.enabled &&
      azurerm_traffic_manager_profile.dns["global"].traffic_routing_method == "Weighted" &&
      azurerm_traffic_manager_profile.dns["regional"].traffic_routing_method == "Performance" &&
      alltrue([for role, ep in azurerm_traffic_manager_azure_endpoint.gateway : ep.target_resource_id == var.stamps[role].gateway_public_ip_id]) &&
      alltrue([for role, origin in azurerm_cdn_frontdoor_origin.regional : origin.host_name == var.stamps[role].hostname &&
        one(origin.private_link).private_link_target_id == var.stamps[role].site_id && one(origin.private_link).location == var.stamps[role].region
      ]) && !azurerm_cdn_frontdoor_origin_group.regional.session_affinity_enabled &&
      azurerm_cdn_frontdoor_route.main.forwarding_protocol == "HttpsOnly" && length(azurerm_cdn_frontdoor_route.main.cache) == 0 &&
      one(azurerm_cdn_frontdoor_custom_domain.app.tls).certificate_type == "CustomerCertificate" &&
      azurerm_cdn_frontdoor_custom_domain.app.host_name == var.listener_host && azurerm_cdn_frontdoor_firewall_policy.main.mode == "Prevention"
    )
    error_message = "The weighted entry must use the protected Front Door with private origins and keep the monitored performance profile ready."
  }
}
run "warmup_alternate" {
  command = plan
  variables { traffic_mode = "canary" }
  assert {
    condition     = azurerm_traffic_manager_external_endpoint.edge.enabled && azurerm_traffic_manager_nested_endpoint.gateways.enabled && azurerm_traffic_manager_external_endpoint.edge.weight == 99 && azurerm_traffic_manager_nested_endpoint.gateways.weight == 1
    error_message = "Canary must enable both paths at a 99:1 DNS weight."
  }
}
run "alternate_only" {
  command = plan
  variables { traffic_mode = "gateways" }
  assert {
    condition     = !azurerm_traffic_manager_external_endpoint.edge.enabled && azurerm_traffic_manager_nested_endpoint.gateways.enabled && azurerm_traffic_manager_nested_endpoint.gateways.minimum_child_endpoints == 1
    error_message = "A regional failover must de-select Front Door and require a healthy gateway child."
  }
}
run "reject_unknown_mode" {
  command = plan
  variables { traffic_mode = "off" }
  expect_failures = [var.traffic_mode]
}
