mock_provider "azurerm" {}
variables {
  name                    = "apitest0123"
  location                = "eastus2"
  publisher_email         = "platform@example.com"
  listener_host           = "api.example.com"
  certificate_identity_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/cert-reader"
  certificate_secret_uri  = "https://assets.vault.azure.net/secrets/api"
}
run "published_and_internal_contracts" {
  command = plan
  assert {
    condition = (
      azurerm_api_management.internal.virtual_network_type == "Internal" &&
      toset(keys(azurerm_api_management_api.scoped)) == toset(["external", "internal"]) &&
      alltrue([for k, api in azurerm_api_management_api.scoped : api.path == k && api.subscription_required &&
        azurerm_api_management_api_operation.status[k].url_template == "/status" &&
        azurerm_api_management_api_operation.status[k].method == "GET" &&
        strcontains(azurerm_api_management_api_policy.enforce[k].xml_content, "/${k}/status") &&
        !azurerm_api_management_subscription.scoped[k].allow_tracing
      ]) &&
      !azurerm_linux_web_app.stamp.public_network_access_enabled && azurerm_linux_web_app.stamp.https_only &&
      azurerm_subnet.main["privateEndpoints"].private_endpoint_network_policies == "NetworkSecurityGroupEnabled" &&
      one(azurerm_application_gateway.regional.url_path_map).default_backend_address_pool_name == "sink" &&
      toset(one(one(azurerm_application_gateway.regional.url_path_map).path_rule).paths) == toset([join("/", ["", "external", "*"])]) &&
      one(azurerm_application_gateway.regional.probe).path == "/status-0123456789abcdef" &&
      one(azurerm_application_gateway.regional.backend_http_settings).protocol == "Https" &&
      one(azurerm_web_application_firewall_policy.regional.policy_settings).mode == "Prevention"
    )
    error_message = "Only the external API should be published through the gateway. The internal API and private backend must retain their network and credential boundaries."
  }
  assert {
    condition = (
      length(azurerm_network_security_group.boundary["privateEndpoints"].security_rule) == 2 &&
      alltrue([for r in azurerm_network_security_group.boundary["privateEndpoints"].security_rule :
        r.destination_port_range == "443" && (r.name == "apim" ? r.access == "Allow" && r.source_address_prefix == "10.40.1.0/24" : r.access == "Deny")
      ]) && toset([for r in one(azurerm_web_application_firewall_policy.regional.managed_rules).managed_rule_set : r.type]) == toset(["OWASP", "Microsoft_BotManagerRuleSet"])
    )
    error_message = "Only API Management may use the backend private endpoint, and both gateway managed rule sets must apply."
  }
}
run "geographic_block" {
  command = plan
  variables {
    blocked_countries         = ["CA", "DE"]
    enable_ip_ddos_protection = true
  }
  assert {
    condition     = azurerm_public_ip.gateway.ddos_protection_mode == "Enabled" && length([for r in azurerm_web_application_firewall_policy.regional.custom_rules : r if r.name == "BlockedCountries" && r.action == "Block" && one(r.match_conditions).operator == "GeoMatch" && toset(one(r.match_conditions).match_values) == toset(["CA", "DE"])]) == 1
    error_message = "The optional geographic restriction must use the configured country list."
  }
}
run "reject_invalid_country" {
  command = plan
  variables { blocked_countries = ["all"] }
  expect_failures = [var.blocked_countries]
}
