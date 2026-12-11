mock_provider "azurerm" {}
variables {
  name                    = "mc-test-east"
  location                = "eastus2"
  listener_host           = "app.example.com"
  certificate_secret_uri  = "https://mctest.vault.azure.net/secrets/listener"
  certificate_identity_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/cert-reader"
}
run "private_stateless_origin_and_waf_gateway" {
  command = plan
  assert {
    condition = (
      azurerm_linux_web_app.stamp.https_only && !azurerm_linux_web_app.stamp.public_network_access_enabled &&
      !azurerm_linux_web_app.stamp.client_affinity_enabled && one(azurerm_linux_web_app.stamp.site_config).app_command_line == local.startup &&
      one(azurerm_application_gateway.regional.http_listener).host_name == var.listener_host &&
      one(azurerm_application_gateway.regional.ssl_certificate).key_vault_secret_id == var.certificate_secret_uri &&
      one(azurerm_application_gateway.regional.backend_http_settings).cookie_based_affinity == "Disabled" &&
      one(azurerm_application_gateway.regional.backend_http_settings).pick_host_name_from_backend_address &&
      one(azurerm_application_gateway.regional.backend_http_settings).protocol == "Https" &&
      one(azurerm_application_gateway.regional.probe).path == "/health" &&
      one(azurerm_web_application_firewall_policy.regional.policy_settings).mode == "Prevention" &&
      one(azurerm_web_application_firewall_policy.regional.custom_rules).action == "Block" &&
      azurerm_private_dns_zone.sites.name == "privatelink.azurewebsites.net" &&
      toset(one(azurerm_private_endpoint.stamp.private_service_connection).subresource_names) == toset(["sites"])
    )
    error_message = "The independent stamp requires private DNS, a private workload and an HTTPS WAF path with stateless affinity."
  }
}
run "reject_versioned_certificate" {
  command = plan
  variables { certificate_secret_uri = "https://mctest.vault.azure.net/secrets/listener/123" }
  expect_failures = [var.certificate_secret_uri]
}
