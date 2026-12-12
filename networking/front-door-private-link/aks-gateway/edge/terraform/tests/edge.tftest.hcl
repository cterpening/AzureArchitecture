mock_provider "azurerm" {}
variables {
  name_suffix             = "privateaks"
  listener_host           = "shop.example.com"
  origin_hostname         = "origin.example.com"
  certificate_uri         = "https://fixture.vault.azure.net/certificates/listener"
  certificate_identity_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/reader"
  private_link_service_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-private-origin-nodes/providers/Microsoft.Network/privateLinkServices/pls-private-origin"
  private_link_region     = "eastus2"
}
run "front_door_to_aks_pls" {
  command = plan
  assert {
    condition = (
      azurerm_cdn_frontdoor_profile.main.sku_name == "Premium_AzureFrontDoor" &&
      azurerm_cdn_frontdoor_origin.regional.certificate_name_check_enabled &&
      azurerm_cdn_frontdoor_origin.regional.host_name == var.origin_hostname && azurerm_cdn_frontdoor_origin.regional.origin_host_header == var.origin_hostname &&
      one(azurerm_cdn_frontdoor_origin.regional.private_link).private_link_target_id == var.private_link_service_id &&
      one(azurerm_cdn_frontdoor_origin.regional.private_link).location == var.private_link_region &&
      azurerm_cdn_frontdoor_route.main.forwarding_protocol == "HttpsOnly" && !azurerm_cdn_frontdoor_route.main.link_to_default_domain &&
      azurerm_cdn_frontdoor_custom_domain.app.host_name == var.listener_host && one(azurerm_cdn_frontdoor_custom_domain.app.tls).certificate_type == "CustomerCertificate" &&
      one(azurerm_cdn_frontdoor_origin_group.regional.health_probe).path == "/health" && one(azurerm_cdn_frontdoor_origin_group.regional.health_probe).protocol == "Https" &&
      azurerm_cdn_frontdoor_firewall_policy.main.mode == "Prevention"
    )
    error_message = "Requests need domain-bound WAF, private AKS PLS, validated origin TLS and HTTPS health probes."
  }
}
run "reject_public_load_balancer_resource_id" {
  command = plan
  variables { private_link_service_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-private-origin-nodes/providers/Microsoft.Network/loadBalancers/public" }
  expect_failures = [var.private_link_service_id]
}
run "reject_shared_dns_name" {
  command = plan
  variables { origin_hostname = "shop.example.com" }
  expect_failures = [var.origin_hostname]
}
